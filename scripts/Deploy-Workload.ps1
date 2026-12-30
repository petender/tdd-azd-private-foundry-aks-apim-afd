#!/usr/bin/env pwsh
# Builds the chat app in ACR and deploys it to the private AKS cluster (azd postprovision hook).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Invoke-Az {
    $output = & az @args
    if ($LASTEXITCODE -ne 0) { throw "az $($args[0]) $($args[1]) failed (exit code $LASTEXITCODE)." }
    $output
}

$required = 'resourceGroupName', 'aksClusterName', 'acrLoginServer', 'workloadIdentityClientId',
    'foundryProjectEndpoint', 'foundryModelDeployment'
foreach ($name in $required) {
    if (-not [Environment]::GetEnvironmentVariable($name)) {
        throw "Missing azd output '$name'. Run 'azd provision' first."
    }
}

$registry = $env:acrLoginServer.Split('.')[0]
$tag = Get-Date -Format 'yyyyMMddHHmmss'
$image = "$($env:acrLoginServer)/foundrychat:$tag"
$subscription = @()
if ($env:AZURE_SUBSCRIPTION_ID) { $subscription = @('--subscription', $env:AZURE_SUBSCRIPTION_ID) }

# ACR Tasks cannot reach a private registry without a dedicated agent pool,
# so public access is opened for the duration of the build only.
Write-Host "Building $image in ACR (public access is temporarily enabled)..."
try {
    Invoke-Az acr update --name $registry --public-network-enabled true --default-action Allow --output none @subscription
    Start-Sleep -Seconds 30
    Invoke-Az acr build --registry $registry --image "foundrychat:$tag" (Join-Path $root 'src/FoundryChat.Web') @subscription
}
finally {
    Invoke-Az acr update --name $registry --default-action Deny --public-network-enabled false --output none @subscription
}

$work = Join-Path ([IO.Path]::GetTempPath()) "foundrychat-$tag"
New-Item -ItemType Directory -Path $work | Out-Null
try {
    foreach ($file in 'serviceaccount.yaml', 'deployment.yaml', 'service.yaml') {
        $content = Get-Content -Raw (Join-Path $root "k8s/$file")
        $content = $content.Replace('IMAGE_PLACEHOLDER', $image).
            Replace('WORKLOAD_CLIENT_ID_PLACEHOLDER', $env:workloadIdentityClientId).
            Replace('FOUNDRY_ENDPOINT_PLACEHOLDER', $env:foundryProjectEndpoint).
            Replace('MODEL_DEPLOYMENT_PLACEHOLDER', $env:foundryModelDeployment)
        Set-Content -Path (Join-Path $work $file) -Value $content
    }

    Write-Host "Deploying to $($env:aksClusterName) with 'az aks command invoke'..."
    $command = 'kubectl apply -f serviceaccount.yaml -f deployment.yaml -f service.yaml && ' +
        'kubectl -n chat-app rollout status deployment/chat-app --timeout=300s'
    Push-Location $work
    try {
        $result = Invoke-Az aks command invoke --resource-group $env:resourceGroupName --name $env:aksClusterName `
            --command $command --file serviceaccount.yaml --file deployment.yaml --file service.yaml `
            --output json @subscription | ConvertFrom-Json
    }
    finally { Pop-Location }

    # 'command invoke' succeeds even when the command inside the cluster fails.
    Write-Host $result.logs
    if ($result.exitCode -ne 0) { throw "Kubernetes deployment failed (exit code $($result.exitCode))." }
}
finally {
    Remove-Item -Recurse -Force $work
}
