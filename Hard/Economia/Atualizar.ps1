$ErrorActionPreference='Stop'
$proj=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$servidor=Join-Path $proj 'Server season 20.2-3'
$refs='System.Xml','System.Xml.Linq','System.Web.Extensions','System.Core','System'
Add-Type -Path "$PSScriptRoot\Catalogo.cs" -ReferencedAssemblies $refs
$catalogo=New-Object -TypeName CatalogoHard -ArgumentList $servidor,$PSScriptRoot
try{$catalogo.Execute()} catch {throw $_.Exception.InnerException.ToString()}
