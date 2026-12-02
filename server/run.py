"""HTTP readiness + transparent WebSocket TCP bridge to the Godot authority.

No game protocol is parsed here: Godot receives the original WS handshake and
binary frames unchanged. Render terminates TLS at the external edge.
"""
import asyncio
import contextlib
import json
import os
from pathlib import Path
import signal

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / '.runtime'
PORT = int(os.environ.get('PORT', '10000'))
GODOT_PORT = int(os.environ.get('GODOT_PORT', '24568'))

async def main():
    if PORT == GODOT_PORT:
        raise SystemExit('Public and internal ports must differ')
    process = await asyncio.create_subprocess_exec(
        str(RUNTIME / 'godot'), '--headless', '--path', str(RUNTIME / 'project'),
        stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT,
        env={**os.environ, 'GODOT_PORT': str(GODOT_PORT)},
    )
    ready = asyncio.Event()
    stopping = asyncio.Event()
    async def log_output():
        async for line in process.stdout:
            print(line.decode(errors='replace').rstrip(), flush=True)
            if b'DEDICATED_READY' in line:
                ready.set()
        stopping.set()
    async def copy(reader, writer):
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
        if writer.can_write_eof():
            with contextlib.suppress(OSError):
                writer.write_eof()
    async def respond(writer, status, payload):
        body = json.dumps(payload).encode()
        writer.write(f'HTTP/1.1 {status}\r\nContent-Type: application/json\r\nContent-Length: {len(body)}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n'.encode() + body)
        await writer.drain()
    async def handle(reader, writer):
        upstream = None
        tasks = []
        try:
            header = await asyncio.wait_for(reader.readuntil(b'\r\n\r\n'), 10)
            lines = header.decode('latin1').split('\r\n')
            method, path, _ = lines[0].split(' ', 2)
            headers = {}
            for line in lines[1:]:
                if ':' in line:
                    key, value = line.split(':', 1)
                    headers[key.lower()] = value.strip()
            healthy = ready.is_set() and process.returncode is None
            if method == 'GET' and path in ['/', '/health']:
                await respond(writer, '200 OK' if healthy else '503 Service Unavailable',
                              {'status': 'ready' if healthy else 'starting', 'game': 'Passing Game', 'protocol': 4})
            elif method == 'GET' and path == '/room' and headers.get('upgrade', '').lower() == 'websocket' and headers.get('sec-websocket-version') == '13' and headers.get('sec-websocket-key') and healthy:
                upstream_reader, upstream = await asyncio.wait_for(asyncio.open_connection('127.0.0.1', GODOT_PORT), 3)
                upstream.write(header)
                await upstream.drain()
                tasks = [asyncio.create_task(copy(reader, upstream)), asyncio.create_task(copy(upstream_reader, writer))]
                # Preserve the other half long enough to forward a WS close reply.
                # Immediate cancellation can turn a graceful close into a reset.
                done, pending = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
                if pending:
                    await asyncio.wait(pending, timeout=3)
            else:
                await respond(writer, '426 Upgrade Required' if path == '/room' else '404 Not Found', {'error': 'Connect using WebSocket at /room'})
        except (OSError, ValueError, asyncio.TimeoutError, asyncio.IncompleteReadError, asyncio.LimitOverrunError):
            pass
        finally:
            for task in tasks:
                task.cancel()
            if tasks:
                await asyncio.gather(*tasks, return_exceptions=True)
            for stream in [upstream, writer]:
                if stream:
                    stream.close()
                    with contextlib.suppress(OSError):
                        await stream.wait_closed()
    loop = asyncio.get_running_loop()
    for sig in [signal.SIGTERM, signal.SIGINT]:
        loop.add_signal_handler(sig, stopping.set)
    logger = asyncio.create_task(log_output())
    try:
        async with await asyncio.start_server(handle, '0.0.0.0', PORT, limit=16384):
            print(f'HTTP/WebSocket gateway listening on {PORT}', flush=True)
            await stopping.wait()
    finally:
        if process.returncode is None:
            print("Stopping dedicated server", flush=True)
            process.terminate()
            try:
                await asyncio.wait_for(process.wait(), 10)
            except asyncio.TimeoutError:
                process.kill()
                await process.wait()
        logger.cancel()
        await asyncio.gather(logger, return_exceptions=True)
    if process.returncode not in [0, -signal.SIGTERM]:
        raise SystemExit(process.returncode or 1)

if __name__ == '__main__':
    asyncio.run(main())
