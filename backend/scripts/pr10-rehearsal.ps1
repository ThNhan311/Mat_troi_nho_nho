[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][ValidateSet('Provision','Build','Test','Serve','PrepareDemo','Verify','Stop','SealCleanup','Cleanup')][string]$Action,
 [Parameter(Mandatory=$true)][string]$PrivateDirectory,
 [Parameter(Mandatory=$true)][string]$JavaHome,
 [ValidatePattern('^[a-f0-9]{64}$')][string]$ExpectedContainerId,
 [string]$Tests,
 [ValidateSet('History','Empty')][string]$Database='History'
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'portable-resources.ps1')
$private=Assert-PrivateRehearsalDirectory $PrivateDirectory
$repo=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$authority=Join-Path $private 'pr10-resource.json'
$ErrorActionPreference='Continue';$javaVersion=(& (Join-Path $JavaHome 'bin/java.exe') -version 2>&1|Out-String);$javaExit=$LASTEXITCODE;$ErrorActionPreference='Stop'
if($javaExit -or $javaVersion -notmatch 'version "21\.'){throw 'A complete JDK21 runtime is required'}
function Save($file,$value){Save-NewPrivateJson $file $value}
if($Action -eq 'Provision'){
 if(Test-Path $authority){throw 'Authority exists; never overwrite/reseed'}
 if($ExpectedContainerId){throw 'Provision creates its own authority'}
 $null=New-Item -ItemType Directory -Path $private -Force
 $image=Get-ApprovedPostgresImage
 $scope=(New-RehearsalSecret).Substring(0,12);$name="fitcenter-pr10-$scope-db";$volume="fitcenter_pr10_${scope}_data"
 $rootPassword=New-RehearsalSecret;$appPassword=New-RehearsalSecret
 $envFile=Join-Path $private 'postgres.private.env'
 [IO.File]::WriteAllText($envFile,"POSTGRES_PASSWORD=$rootPassword`n",[Text.UTF8Encoding]::new($false))
 $rootPassword|ConvertTo-SecureString -AsPlainText -Force|ConvertFrom-SecureString|Set-Content -LiteralPath (Join-Path $private 'postgres.dpapi')
 $appPassword|ConvertTo-SecureString -AsPlainText -Force|ConvertFrom-SecureString|Set-Content -LiteralPath (Join-Path $private 'app.dpapi')
 $listener=New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback,15451);try{$listener.Start()}finally{$listener.Stop()}
 $null=docker --context desktop-linux volume create --label fitcenter.task=pr10-20261130 --label "fitcenter.scope=$scope" $volume
 if($LASTEXITCODE){throw 'Volume creation failed'}
 $id=(docker --context desktop-linux run -d --name $name --label fitcenter.task=pr10-20261130 --label "fitcenter.scope=$scope" -p 127.0.0.1:15451:5432 -v "${volume}:/var/lib/postgresql/data" --env-file $envFile $image).Trim()
 if($LASTEXITCODE -or $id -notmatch '^[a-f0-9]{64}$'){throw 'Container creation failed'}
 $dbs=@("fitcenter_pr10_${scope}_empty_test","fitcenter_pr10_${scope}_history_test")
 Save $authority @{format=1;scope=$scope;containerId=$id;container=$name;volume=$volume;image=$image;port=15451;databases=$dbs;task='pr10-20261130';at=[DateTime]::UtcNow.ToString('o')}
 Remove-Item -LiteralPath $envFile
 $ready=$false
 for($i=0;$i -lt 60;$i++){docker --context desktop-linux exec $id pg_isready -U postgres *> $null;if(!$LASTEXITCODE){$ready=$true;break};Start-Sleep -Milliseconds 500}
 if(!$ready){throw 'New owned PostgreSQL not ready; retain authority for recovery'}
 "CREATE ROLE fitcenter_pr10_app LOGIN PASSWORD '$appPassword' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;"|docker --context desktop-linux exec -i $id psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres|Out-Null
 if($LASTEXITCODE){throw 'Role creation failed'}
 foreach($db in $dbs){"CREATE DATABASE $db OWNER fitcenter_pr10_app;"|docker --context desktop-linux exec -i $id psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres|Out-Null;if($LASTEXITCODE){throw 'Database creation failed'}}
 Write-Host 'Provisioned new private PR10 container/volume, role and two empty DBs on loopback15451';return
}
if(!$ExpectedContainerId){throw 'Full ExpectedContainerId required'}
Assert-LocalDocker
$r=Get-Content -Raw -LiteralPath $authority|ConvertFrom-Json
$i=@(docker --context desktop-linux inspect $ExpectedContainerId|ConvertFrom-Json)[0]
$v=@(docker --context desktop-linux volume inspect $r.volume|ConvertFrom-Json)[0]
$mount=@($i.Mounts|Where-Object Destination -eq '/var/lib/postgresql/data');$binding=@($i.HostConfig.PortBindings.'5432/tcp')
if($r.scope -notmatch '^[a-f0-9]{12}$' -or $r.containerId -ne $ExpectedContainerId -or $i.Id -ne $ExpectedContainerId -or $i.Image -ne $r.image -or $r.port -ne 15451 -or $r.container -ne "fitcenter-pr10-$($r.scope)-db" -or $r.volume -ne "fitcenter_pr10_$($r.scope)_data" -or $i.Config.Labels.'fitcenter.task' -ne 'pr10-20261130' -or $i.Config.Labels.'fitcenter.scope' -ne $r.scope -or $v.Labels.'fitcenter.scope' -ne $r.scope -or $v.Labels.'fitcenter.task' -ne 'pr10-20261130' -or $mount.Count -ne 1 -or $mount[0].Name -ne $r.volume -or $mount[0].Type -ne 'volume' -or $binding.Count -ne 1 -or $binding[0].HostIp -ne '127.0.0.1' -or $binding[0].HostPort -ne '15451'){throw 'PR10 full resource authority mismatch'}
if($Action -eq 'Stop'){if($i.State.Running){$null=docker --context desktop-linux stop --timeout 10 $ExpectedContainerId;if($LASTEXITCODE){throw 'Owned stop failed'}};Write-Host 'Stopped owned PR10 container; volume retained';return}
if(!$i.State.Running){throw 'Verified owned resource is stopped'}
& node (Join-Path $PSScriptRoot 'core-demo-inventory.mjs');if($LASTEXITCODE){throw 'Frozen SQL inventory mismatch'}
$envNames=@('JAVA_HOME','PATH','JAVA_TOOL_OPTIONS','JDK_JAVA_OPTIONS','DB_URL','DB_USERNAME','DB_PASSWORD','PR10_DB_URL','PR10_EMPTY_DB_URL','PR10_GUARD_VERIFIED','PR10_PRIVATE_DIRECTORY','PR10_KIOSK_TOKEN','RUN_PR10_POSTGRES_TESTS','SPRING_PROFILES_ACTIVE','JWT_SECRET','SERVER_PORT','SERVER_ADDRESS','CORS_ALLOWED_ORIGINS')
$saved=@{};foreach($n in $envNames){$saved[$n]=[Environment]::GetEnvironmentVariable($n,'Process')}
try{
 $env:JAVA_HOME=$JavaHome;$env:PATH="$JavaHome/bin;$env:PATH";$env:JAVA_TOOL_OPTIONS='-Duser.timezone=UTC';$env:JDK_JAVA_OPTIONS="-Djdk.net.unixdomain.tmpdir=$private"
 $env:DB_USERNAME='fitcenter_pr10_app';$env:DB_PASSWORD=[Net.NetworkCredential]::new('',((Get-Content -Raw -LiteralPath (Join-Path $private 'app.dpapi')).Trim()|ConvertTo-SecureString)).Password
 $env:PR10_EMPTY_DB_URL="jdbc:postgresql://127.0.0.1:15451/fitcenter_pr10_$($r.scope)_empty_test"
 $env:PR10_DB_URL="jdbc:postgresql://127.0.0.1:15451/fitcenter_pr10_$($r.scope)_history_test";$env:DB_URL=if($Database -eq 'Empty'){$env:PR10_EMPTY_DB_URL}else{$env:PR10_DB_URL}
 $env:PR10_GUARD_VERIFIED='true';$env:PR10_PRIVATE_DIRECTORY=$private;$env:JWT_SECRET=New-RehearsalSecret
 $keyFile=Join-Path $private 'kiosk.dpapi';if(!(Test-Path $keyFile)){(New-RehearsalSecret)|ConvertTo-SecureString -AsPlainText -Force|ConvertFrom-SecureString|Set-Content -LiteralPath $keyFile}
 $env:PR10_KIOSK_TOKEN=[Net.NetworkCredential]::new('',((Get-Content -Raw -LiteralPath $keyFile).Trim()|ConvertTo-SecureString)).Password
 if($Action -eq 'Verify'){Write-Host 'Exact PR10 resource and SQL source authority verified';return}
 if($Action -eq 'Build' -or $Action -eq 'Test'){
  Push-Location (Join-Path $repo 'backend')
  try{
   $args=@('-B','-ntp');if($Action -eq 'Build'){$args+=@('-DskipTests','package')}else{$env:RUN_PR10_POSTGRES_TESTS='true';if($Tests){$args+="-Dtest=$Tests"};$args+='test'}
   $ErrorActionPreference='Continue';& .\mvnw.cmd @args *> (Join-Path $private ($Action.ToLowerInvariant()+'-private.log'));$code=$LASTEXITCODE;$ErrorActionPreference='Stop';if($code){throw "$Action failed; inspect private log"}
   if($Action -eq 'Build'){$ErrorActionPreference='Continue';& .\mvnw.cmd -B -ntp dependency:build-classpath "-Dmdep.outputFile=$private/classpath.txt" *> (Join-Path $private 'classpath-private.log');$code=$LASTEXITCODE;$ErrorActionPreference='Stop';if($code){throw 'Classpath failed'}}
  }finally{Pop-Location}
  Write-Host "$Action completed; inspect fresh XML reports, never add focused to full counts";return
 }
 if($Action -eq 'PrepareDemo'){
  $cp=(Join-Path $repo 'backend/target/classes')+';'+[IO.File]::ReadAllText((Join-Path $private 'classpath.txt')).Trim()
  $ErrorActionPreference='Continue';& (Join-Path $JavaHome 'bin/java.exe') '-Duser.timezone=UTC' -cp $cp (Join-Path $PSScriptRoot 'Pr10Demo.java') $private *> (Join-Path $private 'prepare-demo-private.log');$code=$LASTEXITCODE;$ErrorActionPreference='Stop';if($code){throw 'Prepare failed; never overwrite or reseed authority'};Write-Host 'Prepared fresh Admin-only demo on empty DB';return
 }
 if($Action -eq 'Serve'){
  $env:SPRING_PROFILES_ACTIVE='pr10-rehearsal';$env:JWT_SECRET=New-RehearsalSecret;$env:SERVER_ADDRESS='127.0.0.1';$env:SERVER_PORT='18096';$env:CORS_ALLOWED_ORIGINS='http://localhost:3010,http://localhost:3011,http://localhost:3012'
  $ErrorActionPreference='Continue';& (Join-Path $JavaHome 'bin/java.exe') -jar (Join-Path $repo 'backend/target/fitcenter-0.0.1-SNAPSHOT.jar');$code=$LASTEXITCODE;$ErrorActionPreference='Stop';if($code){throw 'PR10 backend stopped with failure'};return
 }
 if($Action -eq 'Cleanup' -or $Action -eq 'SealCleanup'){
  $oldPg=$env:PGPASSWORD;try{$env:PGPASSWORD=$env:DB_PASSWORD;& node (Join-Path $PSScriptRoot 'pr10-fixture-cleanup.mjs') $private $ExpectedContainerId $(if($Action -eq 'SealCleanup'){'seal'}else{'cleanup'});if($LASTEXITCODE){throw 'Exact UUID cleanup failed; no broad delete is permitted'}}finally{$env:PGPASSWORD=$oldPg};return
 }
}finally{foreach($n in $saved.Keys){[Environment]::SetEnvironmentVariable($n,$saved[$n],'Process')}}
