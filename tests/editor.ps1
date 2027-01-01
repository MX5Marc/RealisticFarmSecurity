param([string]$Runner)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$folder=Join-Path $root 'build/ge'
$editor='C:\Program Files\GIANTS Software\GIANTS_Editor_10.0.14\editor.exe'
if (Get-Process -Name editor -ErrorAction SilentlyContinue) {throw 'An existing Editor session is open. Do not touch it.'}
$asset=Join-Path $root 'dist/FS25_DM_RealisticFarmSecurity.zip'
$null=New-Item -ItemType Directory -Path $folder -Force
if ((Get-Item -LiteralPath $folder).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Unexpected path'}
$out=Join-Path $folder ([DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff'))
$null=New-Item -ItemType Directory -Path $out
$release=Join-Path $out 'release'
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::ExtractToDirectory($asset,$release)
$scriptPath=Join-Path $PSScriptRoot 'inspect.lua'
$scripts=Join-Path $out 'inspection'
$null=New-Item -ItemType Directory -Path $scripts
$run=Join-Path $scripts 'SecurityInspection.lua'
$go="TOOLS='"+$release.Replace('\','/')+"/'"+[Environment]::NewLine+"OUT='"+$out.Replace('\','/')+"/'"+[Environment]::NewLine+"source('"+$scriptPath.Replace('\','/')+"')"
$go=$go.Replace("source('","local function measureGeometry() source('")
$go+=[Environment]::NewLine+@'
end
local watcher={done=false}
local function onFrame(self)
    if self.done then return end
    if getRootNode()==0 then return end
    self.done=true
    measureGeometry()
end
watcher.listener=addDrawListener('SecurityMeasurements',watcher,onFrame)
'@
$header=@'
-- Author: Derwen Modding
-- Name: Inspect Security models
-- Description: Read local packaged equipment models and pivots for this private verification session
-- Namespace: global
-- Hide: no
-- AlwaysLoaded: yes
'@
[IO.File]::WriteAllText($run,$header+[Environment]::NewLine+$go,[Text.UTF8Encoding]::new($false))
$configPath=Join-Path $out 'securityCheck.xml'
$cfg=@'
<?xml version="1.0" encoding="utf-8" standalone="no"?>
<editor version="10.0.14">
    <window_layout x="0" y="0" width="840" height="600" perspective=""/>
    <grid enable="false" subdivisions="24" spacing="1"/>
    <file_recent files=""/>
    <info update_notification="false" dnd_as_reference="false"/>
    <logging file="true"/>
    <show><cameras>false</cameras><audio_sources>false</audio_sources><lights>false</lights><physics>false</physics></show>
    <save>
        <common><gameinstallationpath>C:/Program Files (x86)/Farming Simulator 2025/</gameinstallationpath></common>
        <scripting includedirectories="C:/Program Files/GIANTS Software/GIANTS_Editor_10.0.14/scripts/;C:/Program Files (x86)/Farming Simulator 2025/;"/>
    </save>
    <script_dirs disabledAlwaysLoaded="" paths="CHECKPATH;"/>
    <graphic><renderer>Vulkan</renderer><scalability><performanceClass>Very Low</performanceClass><postProcessAA>Off</postProcessAA></scalability></graphic>
    <language language="0"/>
    <script debug="false" profile="false"/>
</editor>
'@
[IO.File]::WriteAllText($configPath,$cfg.Replace('CHECKPATH',$scripts.Replace('\','/')+'/'),[Text.UTF8Encoding]::new($false))
$stdout=Join-Path $out 'runtime.txt'
$stderr=Join-Path $out 'stderr.txt'
$arguments=@(('"'+$asset+'"'),'-g','"C:/Program Files (x86)/Farming Simulator 2025"','-e',('"'+$editor+'"'),'--editorXML',('"'+$configPath+'"'),'--noPause','--disableAutoOpen','--outputPath',('"'+$out+'"'),'--logPath',('"'+$out+'"'))
Write-Output $out
$stdin=Join-Path $out "answers.txt"
[IO.File]::WriteAllText($stdin,[Environment]::NewLine)
$job=Start-Process -FilePath $Runner -ArgumentList $arguments -WorkingDirectory $out -RedirectStandardInput $stdin -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru -WindowStyle Hidden
$job.WaitForExit()
Get-Content $stdout | Select-String 'ERROR|WARNING|result:|issues|failed' | Select-Object -Last 30
Get-Content -LiteralPath "$out/measurements.xml"
