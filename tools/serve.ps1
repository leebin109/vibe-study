# 로컬 테스트용 작은 웹서버 (내 컴퓨터에서만 열려요: http://localhost:8123/)
# file:// 로 열면 localStorage, 서비스 워커가 제대로 안 돼서 이걸로 테스트해요.
# 실행: powershell -ExecutionPolicy Bypass -File tools\serve.ps1
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [int]$Port = 8123)
$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Serving $Root at http://localhost:$Port/"
$types = @{
  ".html" = "text/html; charset=utf-8"; ".css" = "text/css; charset=utf-8"; ".js" = "application/javascript; charset=utf-8"
  ".json" = "application/json; charset=utf-8"; ".webmanifest" = "application/manifest+json"; ".png" = "image/png"
  ".svg" = "image/svg+xml"; ".md" = "text/plain; charset=utf-8"; ".ico" = "image/x-icon"
}
$rootFull = [System.IO.Path]::GetFullPath($Root)
while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  try {
    $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/')
    $file = [System.IO.Path]::GetFullPath((Join-Path $rootFull $rel))
    if (Test-Path $file -PathType Container) { $file = Join-Path $file "index.html" }
    if ($file.StartsWith($rootFull) -and (Test-Path $file -PathType Leaf)) {
      $bytes = [System.IO.File]::ReadAllBytes($file)
      $ext = [System.IO.Path]::GetExtension($file).ToLower()
      $ctx.Response.ContentType = $(if ($types.ContainsKey($ext)) { $types[$ext] } else { "application/octet-stream" })
      $ctx.Response.Headers.Add("Cache-Control", "no-store")
      $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    } else {
      $ctx.Response.StatusCode = 404
    }
  } catch {
    $ctx.Response.StatusCode = 500
  } finally {
    $ctx.Response.Close()
  }
}
