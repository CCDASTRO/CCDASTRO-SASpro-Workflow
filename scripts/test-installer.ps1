param([string]$Compiler = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe")
$ErrorActionPreference='Stop'
$projectRoot=Split-Path $PSScriptRoot -Parent
$testRoot=Join-Path $env:TEMP ('CCDASTRO-SASpro-InstallerTest-'+[guid]::NewGuid().ToString('N'))
$target=Join-Path $testRoot 'Scripts\installed'
New-Item -ItemType Directory -Path $target -Force | Out-Null
& $Compiler /Q /DTestBuild "/O$testRoot" /FInstallerTest (Join-Path $projectRoot 'installer\workflow.iss')
if ($LASTEXITCODE -ne 0) { throw 'Test installer compilation failed' }
$fixture="[gui]`r`nscript_path=C:\\ExistingScripts;`r`nother_setting=keep`r`n"
if ('saspro' -eq 'siril') { [IO.File]::WriteAllText((Join-Path $target 'test-siril.ini'),$fixture,[Text.UTF8Encoding]::new($false)) }
[IO.File]::WriteAllText((Join-Path $target 'personal-preset.json'),'{"keep":true}')
foreach ($pass in @('install','upgrade')) {
 $run=Start-Process -FilePath (Join-Path $testRoot 'InstallerTest.exe') -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$target`"","/LOG=`"$testRoot\$pass.log`"") -WindowStyle Hidden -Wait -PassThru
 if ($run.ExitCode -ne 0) { throw "Installer $pass failed: $($run.ExitCode)" }
 if (-not (Test-Path -LiteralPath (Join-Path $target 'ccdastro_saspro\_updates.py'))) { throw 'Installed package incomplete' }
}
if ('saspro' -eq 'siril') {
 $config=[IO.File]::ReadAllText((Join-Path $target 'test-siril.ini'))
 $encoded=$target.Replace('\','\\')
 $expected=$fixture.Replace('C:\\ExistingScripts;','C:\\ExistingScripts;'+$encoded+';')
 if ($config -ne $expected) { throw 'Siril settings modified unexpectedly or path duplicated' }
 if (-not (Get-ChildItem -LiteralPath $target -Filter '*.bak')) { throw 'Settings backup missing' }
}
$manual=Split-Path $target -Parent
$legacyLauncher=Join-Path $manual 'CCDASTRO_SASpro_Workflow.py'
$legacyCompanion=Join-Path $manual 'ccdastro_saspro'
$legacyCore=Join-Path $legacyCompanion '_core.py'
New-Item -ItemType Directory -Path $legacyCompanion | Out-Null
[IO.File]::WriteAllText($legacyLauncher,"SCRIPT_NAME='CCDASTRO Workflow 0.1.0'`r`n")
[IO.File]::WriteAllText($legacyCore,"VERSION = '0.2.0'")
$backupRoot=Join-Path $testRoot 'CCDASTRO-test-backups'
foreach($case in 'mismatched','declined','accepted'){
 if($case -eq 'declined'){[IO.File]::WriteAllText($legacyCore,"VERSION = '0.1.0'`r`n")}
 $launcherHash=(Get-FileHash -LiteralPath $legacyLauncher).Hash
 $coreHash=(Get-FileHash -LiteralPath $legacyCore).Hash
 $task=if($case -eq 'declined'){'/BACKUPLEGACY=0'}else{'/BACKUPLEGACY=1'}
 $run=Start-Process -FilePath (Join-Path $testRoot 'InstallerTest.exe') -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$target`"",$task,"/LEGACYROOT=`"$manual`"","/LOG=`"$testRoot\$case.log`"") -WindowStyle Hidden -Wait -PassThru
 if($run.ExitCode -ne 0){throw "Legacy backup $case failed: $($run.ExitCode)"}
 if($case -ne 'accepted'){
  if((Get-FileHash -LiteralPath $legacyLauncher).Hash -ne $launcherHash -or (Get-FileHash -LiteralPath $legacyCore).Hash -ne $coreHash -or (Test-Path -LiteralPath $backupRoot)){throw "Legacy files changed in $case"}
 }else{
  $backup=@(Get-ChildItem -LiteralPath $backupRoot -Directory)
  if($backup.Count -ne 1 -or (Test-Path -LiteralPath $legacyLauncher) -or (Test-Path -LiteralPath $legacyCompanion)){throw 'Expected both legacy paths to move'}
  if((Get-FileHash -LiteralPath (Join-Path $backup[0].FullName 'CCDASTRO_SASpro_Workflow.py')).Hash -ne $launcherHash -or (Get-FileHash -LiteralPath (Join-Path $backup[0].FullName 'ccdastro_saspro/_core.py')).Hash -ne $coreHash){throw 'Legacy backup bytes differ'}
 }
}
$uninstall=Start-Process -FilePath (Join-Path $target '.uninstall\unins000.exe') -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -WindowStyle Hidden -Wait -PassThru
if ($uninstall.ExitCode -ne 0) { throw 'Uninstall failed' }
if (Test-Path -LiteralPath (Join-Path $target 'ccdastro_saspro\_updates.py')) { throw 'Package was not uninstalled' }
if ([IO.File]::ReadAllText((Join-Path $target 'personal-preset.json')) -ne '{"keep":true}') { throw 'Personal preset changed' }
if ('saspro' -eq 'siril' -and [IO.File]::ReadAllText((Join-Path $target 'test-siril.ini')) -ne $fixture) { throw 'Uninstall did not restore script paths' }
if(!(Test-Path -LiteralPath (Join-Path $backup[0].FullName 'CCDASTRO_SASpro_Workflow.py'))){throw 'Uninstall removed the legacy backup'}
Write-Output 'SASpro: legacy mismatch, decline, acceptance, and backup preservation passed. Isolated install, repeated upgrade, uninstall and personal-file preservation passed.'
