param([ValidateSet("Windows","iOS","Both","Black21","Arcade","Tour","Night","Pro","Sound","Rivals","Chronicles","Studio","Paint","Detail","Modular")][string]$Target="Both",[string]$Engine=$env:GODOT,[switch]$Store,[switch]$TestFlight,[ValidatePattern('^ios(-[0-9]+)?$')][string]$IosOutput='ios')
$ErrorActionPreference='Stop'
if($TestFlight -and $Store){throw 'Choose either Store or TestFlight'}
$root=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
if(!$Engine){$Engine='godot'}
function Invoke-NightlineEngine {
  & $Engine --headless --path app @args
  if($LASTEXITCODE -ne 0){throw "Godot failed: $LASTEXITCODE"}
}
node tools/catalog.mjs
if($LASTEXITCODE -ne 0){throw 'Invalid catalog'}
node tools/check-skins.mjs
if($LASTEXITCODE -ne 0){throw 'Missing skin source or license'}
New-Item -ItemType Directory -Force -Path release | Out-Null
Invoke-NightlineEngine --editor --import
if($Target -ne 'iOS'){
  $preset=(Resolve-Path 'app/export_presets.cfg').Path
  $template=Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable\windows_release_x86_64.exe'
  $before=[IO.File]::ReadAllBytes($preset)
  try {
    if(Test-Path -LiteralPath $template){
      $config=[Text.Encoding]::UTF8.GetString($before).Replace('[preset.0.options]',"[preset.0.options]`ncustom_template/release=`"$($template.Replace('\','/'))`"")
      [IO.File]::WriteAllText($preset,$config,[Text.UTF8Encoding]::new($false))
    }
    if($Target -eq 'Black21'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Black21.exe
    }elseif($Target -eq 'Modular'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Modular.exe
    }elseif($Target -eq 'Detail'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Detail.exe
    }elseif($Target -eq 'Paint'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Paint.exe
    }elseif($Target -eq 'Studio'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Studio.exe
    }elseif($Target -eq 'Chronicles'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Chronicles.exe
    }elseif($Target -eq 'Rivals'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Rivals.exe
    }elseif($Target -eq 'Sound'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Sound.exe
    }elseif($Target -eq 'Pro'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Pro.exe
    }elseif($Target -eq 'Night'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Night.exe
    }elseif($Target -eq 'Tour'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Tour.exe
    }elseif($Target -eq 'Arcade'){
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush-Arcade.exe
    }else{
      Invoke-NightlineEngine --export-release Windows ../release/NightlineRush.exe
    }
  }finally{[IO.File]::WriteAllBytes($preset,$before)}
}
if($Target -in 'iOS','Both'){
  New-Item -ItemType Directory -Force -Path "release/$IosOutput" | Out-Null
  Invoke-NightlineEngine --export-release iOS "../release/$IosOutput/NightlineRush.xcodeproj"
  if($TestFlight){node tools/native.mjs "release/$IosOutput" --testflight}elseif($Store){node tools/native.mjs "release/$IosOutput" --store}else{node tools/native.mjs "release/$IosOutput"}
  if($LASTEXITCODE -ne 0){throw 'Native integration failed'}
}

