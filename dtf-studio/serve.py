"""Lance DTF Studio sur cet ordinateur : python serve.py, puis ouvrir http://localhost:8080"""
import functools, http.server, pathlib, sys

class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map,
                      ".js": "text/javascript", ".mjs": "text/javascript", ".wasm": "application/wasm"}

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

port = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
print(f"DTF Studio : http://localhost:{port}  (Ctrl+C pour arrêter)")
http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=pathlib.Path(__file__).parent)).serve_forever()
