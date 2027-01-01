# Servidor local da mesa de teste. Serve so os arquivos desta pasta, so em localhost.
$raiz = $PSScriptRoot
$tipos = @{ '.html' = 'text/html; charset=utf-8'; '.glb' = 'model/gltf-binary'; '.png' = 'image/png'; '.json' = 'application/json' }
$l = [System.Net.HttpListener]::new()
$l.Prefixes.Add('http://localhost:8766/')
$l.Start()
Write-Output 'Mesa de teste em http://localhost:8766/  (feche esta janela para parar)'
while ($l.IsListening) {
    $c = $l.GetContext()
    try {
        $rel = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath).TrimStart('/')
        if (-not $rel) { $rel = 'mesa.html' }
        $alvo = [IO.Path]::GetFullPath((Join-Path $raiz $rel))
        $tipo = $tipos[[IO.Path]::GetExtension($alvo).ToLower()]
        if ($tipo -and $alvo.StartsWith($raiz + [IO.Path]::DirectorySeparatorChar) -and (Test-Path -LiteralPath $alvo -PathType Leaf)) {
            $b = [IO.File]::ReadAllBytes($alvo)
            $c.Response.ContentType = $tipo
            $c.Response.Headers.Add('Cache-Control', 'no-store')
            $c.Response.ContentLength64 = $b.Length
            $c.Response.OutputStream.Write($b, 0, $b.Length)
        }
        else { $c.Response.StatusCode = 404 }
        $c.Response.Close()
    }
    catch { }
}
