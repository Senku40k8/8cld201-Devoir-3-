param(
    [int]$Nombre = 30,
    [string]$Url = "http://localhost:8080/lent"
)

for ($i = 1; $i -le $Nombre; $i++) {
    $reponse = Invoke-RestMethod -Uri $Url
    Write-Output ("requete {0} : {1} ms" -f $i, $reponse.dureeMs)
}
