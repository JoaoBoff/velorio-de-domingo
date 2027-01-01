# Servidor local da previa das cartas. Serve so os arquivos desta pasta, so em localhost.
$raiz = $PSScriptRoot
$tipos = @{ '.html' = 'text/html; charset=utf-8'; '.png' = 'image/png'; '.json' = 'application/json; charset=utf-8' }
$l = [System.Net.HttpListener]::new()
$l.Prefixes.Add('http://localhost:8767/')
$l.Start()
Write-Output 'Previa das cartas em http://localhost:8767/  (feche esta janela para parar)'
while ($l.IsListening) {
    $c = $l.GetContext()
    try {
        $rel = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath).TrimStart('/')
        if (-not $rel) { $rel = 'index.html' }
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
