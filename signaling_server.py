#!/usr/bin/env python3
"""
WebRTC signaling server for QTE Duel.
Relays SDP offers/answers and ICE candidates between two players.

Install: pip install websockets
Run:     python signaling_server.py
"""

import asyncio
import json
import logging
import websockets

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

PORT = 9090


class GameSession:
    def __init__(self):
        self.host = None
        self.client = None

    def is_full(self):
        return self.host is not None and self.client is not None

    def peer_of(self, ws):
        if ws is self.host:
            return self.client
        if ws is self.client:
            return self.host
        return None

    def remove(self, ws):
        if ws is self.host:
            self.host = None
        elif ws is self.client:
            self.client = None


session = GameSession()


async def send(ws, msg: dict):
    try:
        await ws.send(json.dumps(msg))
    except Exception:
        pass


async def handler(ws):
    global session

    if session.is_full():
        await send(ws, {"type": "error", "reason": "session_full"})
        return

    if session.host is None:
        session.host = ws
        role = "host"
        logging.info("Host connected")
        await send(ws, {"type": "role", "role": "host"})
        await send(ws, {"type": "waiting"})
    else:
        session.client = ws
        role = "client"
        logging.info("Client connected")
        await send(ws, {"type": "role", "role": "client"})
        # Tell host to start the WebRTC offer
        await send(session.host, {"type": "peer_joined"})

    try:
        async for raw in ws:
            try:
                msg = json.loads(raw)
            except json.JSONDecodeError:
                continue

            peer = session.peer_of(ws)
            if peer is None:
                continue

            msg_type = msg.get("type", "")
            if msg_type in ("offer", "answer", "candidate"):
                await send(peer, msg)
            else:
                logging.warning("Unknown message type from %s: %s", role, msg_type)

    except websockets.ConnectionClosed:
        pass
    finally:
        logging.info("%s disconnected", role)
        peer = session.peer_of(ws)
        session.remove(ws)

        if peer is not None:
            await send(peer, {"type": "peer_disconnected"})

        # Reset session when either player leaves so the next pair can connect.
        if session.host is None and session.client is None:
            session = GameSession()
            logging.info("Session reset")


async def main():
    logging.info("Signaling server listening on ws://0.0.0.0:%d", PORT)
    async with websockets.serve(handler, "0.0.0.0", PORT):
        await asyncio.get_event_loop().create_future()  # run forever


if __name__ == "__main__":
    asyncio.run(main())
