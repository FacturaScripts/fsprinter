# Empaqueta la app de Windows ya compilada (flutter build windows --release) en
# dist/: el instalador que usan la web y el aviso de actualización, y un zip
# portable (Flutter no genera un único .exe).
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/../.."

$bundle = 'build/windows/x64/runner/Release'
$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s*([\d.]+)').Matches[0].Groups[1].Value

# runtime de Visual C++, que no está en todos los equipos
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    Copy-Item "$env:SystemRoot/System32/$dll" $bundle
}

New-Item -ItemType Directory -Force dist | Out-Null
Compress-Archive -Path "$bundle/*" -DestinationPath dist/FSPrinter-windows-Portable.zip -Force

& "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe" "/DAppVersion=$version" packaging/windows/fsprinter.iss
if ($LASTEXITCODE) { exit $LASTEXITCODE }
