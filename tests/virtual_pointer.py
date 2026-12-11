"""Send pointer input to the nested Niri socket only (wlr-virtual-pointer v1)."""
import socket
import struct
import time


def drag(display, travel=-170, steps=7, y=500):
    xs = [500 + round(travel * i / (steps - 1)) for i in range(steps)]
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(3)
        sock.connect(str(display))

        def send(obj, opcode, *words):
            sock.sendall(struct.pack(f"=IHH{len(words)}I", obj, opcode, 8 + 4*len(words), *words))

        send(1, 1, 2)  # wl_display.get_registry
        send(1, 0, 3)  # wl_display.sync
        interface = b"zwlr_virtual_pointer_manager_v1\0"
        manager = None
        with sock.makefile("rb") as events:
            while True:
                obj, opcode, size = struct.unpack("=IHH", events.read(8))
                payload = events.read(size - 8)
                if obj == 3:
                    break
                if obj == 2 and opcode == 0 and payload[8:].startswith(interface):
                    manager = struct.unpack_from("=I", payload)[0]
        assert manager, "missing wlr virtual pointer"
        padded = interface.ljust((len(interface) + 3) & ~3, b"\0")
        send(2, 0, manager, len(interface), *struct.unpack(f"={len(padded)//4}I", padded), 1, 4)
        send(4, 0, 0, 5)  # default seat
        for index, x in enumerate(xs):
            send(5, 1, index*30, x, y, 1000, 1000)
            if index in (1, len(xs) - 1):
                send(5, 2, index*30, 0x110, int(index == 1))
            send(5, 4)  # frame
            time.sleep(.03)
