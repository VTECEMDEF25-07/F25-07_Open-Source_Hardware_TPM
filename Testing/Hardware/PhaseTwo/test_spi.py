"""Check the phase-two DE25 image over its physical TPM FIFO SPI interface."""

import argparse
from contextlib import ExitStack, contextmanager
import ctypes as c
from datetime import datetime, timezone
from hashlib import file_digest, sha256
import json
import os
from pathlib import Path
import struct
import subprocess
import time


UINT = c.c_uint32
HANDLE = c.c_void_p
PUINT = c.POINTER(UINT)
PHANDLE = c.POINTER(HANDLE)
SPI_RATES = (100_000, 1_000_000, 15_000_000)
ACCESS, STATUS, FIFO, DID_VID = 0x0000, 0x0018, 0x0024, 0x0F00
TPM_HEADER = struct.Struct(">HII")
NO_SESSIONS = 0x8001
SESSIONS = 0x8002
RESEED_REQUESTS = 1026


@contextmanager
def board_lock():
    kernel = c.WinDLL("kernel32", use_last_error=True)
    kernel.CreateMutexW.argtypes = [HANDLE, c.c_int, c.c_wchar_p]
    kernel.CreateMutexW.restype = HANDLE
    kernel.WaitForSingleObject.argtypes = [HANDLE, UINT]
    kernel.WaitForSingleObject.restype = UINT
    kernel.ReleaseMutex.argtypes = [HANDLE]
    kernel.CloseHandle.argtypes = [HANDLE]
    mutex = kernel.CreateMutexW(None, False, r"Local\CodexDE25Hardware")
    if not mutex:
        raise c.WinError(c.get_last_error())
    try:
        result = kernel.WaitForSingleObject(mutex, 0)
        if result == 0xFFFFFFFF:
            raise c.WinError(c.get_last_error())
        if result not in (0, 0x80):
            raise RuntimeError("DE25 is in use by another board session")
        try:
            yield
        finally:
            kernel.ReleaseMutex(mutex)
    finally:
        kernel.CloseHandle(mutex)


class D2xx:
    def __init__(self):
        self.dll = c.WinDLL(str(Path(os.environ["SystemRoot"]) / "System32/ftd2xx.dll"))
        signatures = {
            "CreateDeviceInfoList": [PUINT],
            "GetDeviceInfoDetail": [UINT, PUINT, PUINT, PUINT, PUINT, HANDLE, HANDLE, PHANDLE],
            "OpenEx": [c.c_char_p, UINT, PHANDLE],
            "Close": [HANDLE],
            "ResetDevice": [HANDLE],
            "SetUSBParameters": [HANDLE, UINT, UINT],
            "SetTimeouts": [HANDLE, UINT, UINT],
            "SetLatencyTimer": [HANDLE, c.c_ubyte],
            "SetBitMode": [HANDLE, c.c_ubyte, c.c_ubyte],
            "Purge": [HANDLE, UINT],
            "Write": [HANDLE, HANDLE, UINT, PUINT],
            "Read": [HANDLE, HANDLE, UINT, PUINT],
        }
        for name, argtypes in signatures.items():
            function = getattr(self.dll, "FT_" + name)
            function.argtypes = argtypes
            function.restype = UINT

    def call(self, name, *args):
        status = getattr(self.dll, "FT_" + name)(*args)
        if status:
            raise OSError(f"FT_{name} failed with D2XX status {status}")

    def find(self, requested):
        count = UINT()
        self.call("CreateDeviceInfoList", c.byref(count))
        adapters = []
        for index in range(count.value):
            flags, kind, ident, location = (UINT() for _ in range(4))
            serial = c.create_string_buffer(16)
            description = c.create_string_buffer(64)
            handle = HANDLE()
            self.call(
                "GetDeviceInfoDetail", index, c.byref(flags), c.byref(kind), c.byref(ident),
                c.byref(location), serial, description, c.byref(handle),
            )
            if ident.value == 0x04036014 and kind.value == 8 and serial.value.decode() == requested:
                adapters.append({"description": description.value.decode(), "serial": requested})
        if len(adapters) != 1:
            raise RuntimeError(f"Expected one available FT232H SPI adapter with serial {requested}")
        return adapters[0]


class Spi:
    """Mode 0 using the FT232H SCK/MOSI/MISO and its manual CS/reset outputs."""

    def __init__(self, driver, handle, hz):
        self.driver = driver
        self.handle = handle
        self.control("ResetDevice")
        self.control("SetUSBParameters", 65536, 65536)
        self.control("SetTimeouts", 700, 700)
        self.control("SetLatencyTimer", 2)
        self.control("SetBitMode", 0, 0)
        self.control("SetBitMode", 0, 2)
        time.sleep(0.05)
        self.control("Purge", 3)
        self.write(b"\xaa\x87")
        if self.read(2) != b"\xfa\xaa":
            raise RuntimeError("MPSSE synchronization failed")
        divider = 30_000_000 // hz - 1
        # Disable divide-by-five, adaptive/three-phase clocking and USB loopback.
        self.write(bytes((0x8A, 0x97, 0x8D, 0x85, 0x86)) + struct.pack("<H", divider))

    def control(self, name, *args):
        self.driver.call(name, self.handle, *args)

    def write(self, data):
        count = UINT()
        self.control("Write", c.create_string_buffer(data), len(data), c.byref(count))
        if count.value != len(data):
            raise OSError(f"MPSSE write transferred {count.value}/{len(data)} bytes")

    def read(self, size):
        data, count = c.create_string_buffer(size), UINT()
        self.control("Read", data, size, c.byref(count))
        if count.value != size:
            raise TimeoutError(f"MPSSE read transferred {count.value}/{size} bytes")
        return data.raw

    def pins(self, value):
        # DBUS0/1/3/4 are SCK/MOSI/CS#/reset#. DBUS2 is MISO input.
        self.write(bytes((0x80, value, 0x1B)))

    def reset_tpm(self):
        self.pins(0x08)
        time.sleep(0.05)
        self.pins(0x18)
        time.sleep(0.25)

    def exchange(self, data):
        # Clock bytes MSB first, write on falling edges, sample on rising edges.
        self.write(b"\x31" + struct.pack("<H", len(data) - 1) + data + b"\x87")
        return self.read(len(data))

    def transfer(self, address, *, read=0, write=b""):
        size = read or len(write)
        if not 1 <= size <= 64 or (read and write):
            raise ValueError("Specify one read or write of 1 to 64 bytes")
        header = bytes(((0xC0 if read else 0x40) | (size - 1), 0xD4))
        self.pins(0x10)
        try:
            ready = self.exchange(header + struct.pack(">H", address))[-1]
            waits = 0
            while not ready & 1 and waits < 40:
                ready = self.exchange(b"\x00" if read else write[:1])[0]
                waits += 1
            if not ready & 1:
                raise TimeoutError(f"SPI readiness timeout at TPM address 0x{address:04x}")
            if read:
                return self.exchange(bytes(read))
            # The serializer consumes the first write byte on a ready wait cycle.
            remaining = write[1:] if waits else write
            if remaining:
                self.exchange(remaining)
            return b""
        finally:
            self.pins(0x18)


class Tpm:
    def __init__(self, spi):
        self.spi = spi
        self.spi.transfer(ACCESS, write=b"\x02")
        self.locality = self.spi.transfer(ACCESS, read=1)[0]
        expect("TPM locality 0 ACCESS", self.locality, 0xA1)
        identity = self.spi.transfer(DID_VID, read=4)
        expect("TPM DID/VID", identity, bytes.fromhex("37305456"))
        self.identity = identity.hex()

    def poll(self, mask, operation):
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            status = self.spi.transfer(STATUS, read=1)[0]
            if status != 0xFF and status & mask:
                return
            time.sleep(0.001)
        raise TimeoutError(f"{operation} timed out waiting for TPM_STS mask 0x{mask:02x}")

    def command(self, code, payload=b"", *, tag=NO_SESSIONS):
        packet = TPM_HEADER.pack(tag, TPM_HEADER.size + len(payload), code) + payload
        # After completion, the first write leaves Completion and the second enters Ready.
        self.spi.transfer(STATUS, write=b"\x40")
        self.spi.transfer(STATUS, write=b"\x40")
        self.poll(0x40, "Command readiness")
        for offset in range(0, len(packet), 64):
            self.spi.transfer(FIFO, write=packet[offset:offset + 64])
        self.spi.transfer(STATUS, write=b"\x20")
        self.poll(0x10, f"TPM command 0x{code:08x}")
        header = self.spi.transfer(FIFO, read=TPM_HEADER.size)
        response_tag, size, rc = TPM_HEADER.unpack(header)
        if response_tag != (NO_SESSIONS if rc else tag) or not TPM_HEADER.size <= size <= 4096:
            raise RuntimeError(f"Invalid TPM response header {header.hex()}")
        body = bytearray()
        for offset in range(TPM_HEADER.size, size, 64):
            body.extend(self.spi.transfer(FIFO, read=min(size - offset, 64)))
        if rc:
            raise RuntimeError(f"TPM command 0x{code:08x} returned rc=0x{rc:08x}, size={size}")
        return bytes(body)


def expect(label, actual, expected):
    if actual != expected:
        raise RuntimeError(f"{label}: expected {expected!r}, received {actual!r}")


def startup(tpm, checks):
    checks["transport"] = {"did_vid_wire": tpm.identity, "locality0_access": hex(tpm.locality)}
    expect("TPM2_Startup response", tpm.command(0x144, b"\x00\x00"), b"")
    checks["startup"] = {"type": "TPM_SU_CLEAR"}


def getrandom_block(tpm, requested=32):
    body = tpm.command(0x17B, struct.pack(">H", requested))
    if len(body) != 34 or body[:2] != b"\x00\x20":
        raise RuntimeError("TPM2_GetRandom did not return a 32-byte TPM2B")
    block = body[2:]
    if block == bytes(32):
        raise RuntimeError("TPM2_GetRandom returned an all-zero block")
    return block


def reseed_acceptance(tpm, checks):
    startup(tpm, checks)
    observed = set()
    rolling = sha256()
    started = time.monotonic()
    try:
        for request in range(1, RESEED_REQUESTS + 1):
            try:
                block = getrandom_block(tpm)
            except (OSError, RuntimeError) as error:
                raise RuntimeError(f"GetRandom request {request}: {error}") from error
            digest = sha256(block).digest()
            if digest in observed:
                raise RuntimeError(f"GetRandom request {request} returned a duplicate block")
            observed.add(digest)
            rolling.update(block)
    finally:
        checks["reseed_run"] = {
            "blocks_checked": len(observed),
            "elapsed_seconds": round(time.monotonic() - started, 3),
            "rolling_sha256": rolling.hexdigest(),
        }


def pcr_extend_acceptance(tpm, checks):
    startup(tpm, checks)
    # PCR 8 is enabled for empty authorization on the engineering profile.
    # Read PCRs 7, 8 and 9 together to check the neighboring RAM words.
    read_selection = bytes.fromhex("00000001000b03800300")
    digest_size = b"\x00\x20"
    empty = bytes(32)

    def check_pcrs(counter, digest):
        reply = struct.pack(">I", counter) + read_selection + struct.pack(">I", 3)
        reply += digest_size + empty + digest_size + digest + digest_size + empty
        expect(f"TPM2_PCR_Read PCRs 7-9 after {counter} extends",
               tpm.command(0x17E, read_selection), reply)

    digest = empty
    check_pcrs(0, digest)
    checks["pcr_extend"] = {"index": 8, "unchanged_neighbors": [7, 9], "extends": []}
    # PCR handle, authorization size, empty TPM_RS_PW session, digest count,
    # and SHA-256 identifier precede the measurement.
    prefix = bytes.fromhex("000000080000000940000009000000000000000001000b")
    for count, measurement in enumerate((bytes(range(32)), bytes(range(255, 223, -1))), 1):
        expect("TPM2_PCR_Extend empty session response",
               tpm.command(0x182, prefix + measurement, tag=SESSIONS),
               bytes.fromhex("000000000000010000"))
        digest = sha256(digest + measurement).digest()
        check_pcrs(count, digest)
        checks["pcr_extend"]["extends"].append(
            {"update_counter": count, "measurement": measurement.hex(), "pcr8": digest.hex()}
        )


def acceptance(tpm, checks):
    startup(tpm, checks)
    message = b"abc"
    digest = sha256(message).digest()
    hash_request = struct.pack(">H", len(message)) + message + bytes.fromhex("000b40000007")
    hash_response = bytes.fromhex("0020") + digest + bytes.fromhex("8024400000070000")
    expect("TPM2_Hash SHA-256 response", tpm.command(0x17D, hash_request), hash_response)
    checks["sha256"] = {"message": message.decode(), "digest": digest.hex()}

    # Read all 24 reset PCRs over three pages, each spanning multiple FIFO frames.
    bank = bytes.fromhex("00000001000b03")
    capability = bytes.fromhex("000000050000000000000001")
    expect("TPM2_GetCapability PCRS", tpm.command(0x17A, capability),
           bytes.fromhex("0000000005") + bank + b"\xff\xff\xff")
    for page in range(3):
        requested = bytes(page) + bytes([0xFF]) * (3 - page)
        selected = bytes(page) + b"\xff" + bytes(2 - page)
        pcr_reply = bytes(4) + bank + selected + struct.pack(">I", 8)
        pcr_reply += (b"\x00\x20" + bytes(32)) * 8
        expect(f"TPM2_PCR_Read page {page + 1}", tpm.command(0x17E, bank + requested), pcr_reply)
    checks["pcr"] = {"bank": "SHA-256", "count": 24, "pages": 3, "update_count": 0}

    samples = []
    for request in (32, 33):
        sample = getrandom_block(tpm, request)
        if sample in samples:
            raise RuntimeError("TPM2_GetRandom returned a repeated block")
        samples.append(sample)
    checks["getrandom"] = {"requested": [32, 33], "returned": [32, 32],
                           "sample_sha256": [sha256(sample).hexdigest() for sample in samples]}

    expect("TPM2_Hash after GetRandom", tpm.command(0x17D, hash_request), hash_response)
    checks["sha256"]["verified_again_after_getrandom"] = True


def aes_cfb128(tpm, data, decrypt, iv):
    handle = 0x80000000
    auth = bytes.fromhex("400000090000000000")
    payload = struct.pack(">II", handle, len(auth)) + auth
    payload += struct.pack(">H", len(data)) + data + struct.pack(">BHH", decrypt, 0x0043, len(iv)) + iv
    return tpm.command(0x193, payload, tag=SESSIONS)


def aes_reply(data, iv_out):
    parameters = struct.pack(">H", len(data)) + data + struct.pack(">H", len(iv_out)) + iv_out
    return struct.pack(">I", len(parameters)) + parameters + bytes.fromhex("0000010000")


def aes_max_payload(tpm, iv, checks):
    plaintext = bytes((index * 73 + index // 256) % 256 for index in range(1024))
    # Independent OpenSSL AES-256-CFB128 result for the public NIST fixture key
    # and IV 000102030405060708090a0b0c0d0e0f, with the plaintext above.
    expected_digest = "4c707557bf336c81a9eb693e33291007ece642568034fe9e092c61656d28ebb1"
    expected_iv = bytes.fromhex("fe39797e3af0a947cc1f117c0a08e019")

    encrypted_reply = aes_cfb128(tpm, plaintext, False, iv)
    expect("1024-byte AES encrypt wire response size", TPM_HEADER.size + len(encrypted_reply), 1063)
    # Skip the four-byte parameter size and two-byte TPM2B data size.
    ciphertext = encrypted_reply[6:6 + len(plaintext)]
    expect("1024-byte AES ciphertext SHA-256", sha256(ciphertext).hexdigest(), expected_digest)
    expect("1024-byte AES encrypt framing and continuation IV",
           encrypted_reply, aes_reply(ciphertext, expected_iv))
    checks["encrypt"] = {"data_bytes": len(ciphertext), "response_bytes": 1063,
                         "sha256": expected_digest, "iv_out": expected_iv.hex()}

    decrypted_reply = aes_cfb128(tpm, ciphertext, True, iv)
    expect("1024-byte AES decrypt wire response size", TPM_HEADER.size + len(decrypted_reply), 1063)
    expect("1024-byte AES decrypt plaintext, framing and continuation IV",
           decrypted_reply, aes_reply(plaintext, expected_iv))
    checks["decrypt"] = {"data_bytes": len(plaintext), "response_bytes": 1063,
                         "sha256": sha256(plaintext).hexdigest(), "iv_out": expected_iv.hex()}


def aes_fixture_control(quartus_stp, mode, expected, checks):
    script = Path(__file__).with_name("run_board.tcl").resolve()
    try:
        result = subprocess.run([str(quartus_stp), "-t", str(script), mode], check=False,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, timeout=250)
    except subprocess.TimeoutExpired as error:
        output = (error.stdout or b"").decode(errors="replace")
        checks[mode] = {"timed_out": True, "output": output}
        raise RuntimeError(f"JTAG {mode} timed out") from error
    checks[mode] = {"exit_code": result.returncode, "output": result.stdout}
    if result.returncode or expected not in result.stdout.splitlines():
        raise RuntimeError(f"JTAG {mode} did not produce {expected}")


def aes_acceptance(tpm, checks, quartus_stp):
    startup(tpm, checks)
    # NIST SP 800-38A F.3.17 AES-256 CFB128, first two full blocks.
    iv = bytes(range(16))
    plaintext = bytes.fromhex("6bc1bee22e409f96e93d7e117393172a ae2d8a571e03ac9c9eb76fac45af8e51")
    ciphertext = bytes.fromhex("dc7e84bfda79164b7ecd8486985d3860 39ffed143b28b1c832113c6331e5407b")
    next_iv = ciphertext[-16:]
    try:
        aes_fixture_control(quartus_stp, "aes-open", "DE25_PHASE_TWO_AES_FIXTURE_HELD", checks)
        for operation, source, expected in (("encrypt", plaintext, ciphertext),
                                            ("decrypt", ciphertext, plaintext)):
            result = aes_cfb128(tpm, source, operation == "decrypt", iv)
            expect(f"TPM2_EncryptDecrypt2 AES-256 {operation}", result, aes_reply(expected, next_iv))
            checks[operation] = {"bytes": len(expected), "data": expected.hex(), "iv_out": next_iv.hex()}
        checks["max_payload"] = {}
        aes_max_payload(tpm, iv, checks["max_payload"])
    finally:
        try:
            aes_fixture_control(quartus_stp, "aes-close", "DE25_PHASE_TWO_PASS aes-close", checks)
        except (OSError, RuntimeError):
            # Invalidate any retained fixture if JTAG cleanup itself fails.
            tpm.spi.reset_tpm()
            raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True, help="Exact FT232H SPI adapter serial")
    parser.add_argument("--detect", action="store_true", help="List the matching adapter without opening it")
    parser.add_argument("--hz", choices=SPI_RATES, type=int, help="SPI clock (default 100 kHz, or 15 MHz for --reseed-run)")
    parser.add_argument("--sof", type=Path, help="Path to the already-programmed volatile image for the record")
    parser.add_argument("--output", type=Path, help="New JSON evidence file")
    test_modes = parser.add_mutually_exclusive_group()
    test_modes.add_argument("--aes-kat", action="store_true", help="Run only the AES-256 SPI fixture KAT")
    test_modes.add_argument("--live-aes", action="store_true", help="Test JTAG live AES generation after SPI Startup")
    test_modes.add_argument("--live-rsa", action="store_true", help="Test fresh RSA2048 generation and public/private round trip after Startup")
    test_modes.add_argument("--reseed-run", action="store_true",
                            help="Check 1,026 consecutive 32-byte GetRandom responses after one Startup")
    test_modes.add_argument("--pcr-extend", action="store_true",
                            help="Check two real SHA-256 PCR extends and adjacent reset values")
    parser.add_argument("--idle-seconds", type=float, default=0, help="Wait after Startup before testing live key generation")
    parser.add_argument("--quartus-bin", type=Path, default=Path("C:/altera_pro/26.1/quartus/bin64"))
    args = parser.parse_args()
    hz = args.hz or (15_000_000 if args.reseed_run else 100_000)
    driver = D2xx()
    if args.detect:
        print(json.dumps(driver.find(args.serial), indent=2))
        return 0
    if not args.sof or args.sof.suffix.lower() != ".sof" or not args.output:
        parser.error("Acceptance requires --sof and --output")
    quartus_stp = args.quartus_bin / "quartus_stp.exe"
    live_mode = "live-rsa" if args.live_rsa else "live-aes" if args.live_aes else None
    if not 0 <= args.idle_seconds <= 240 or (args.idle_seconds and not live_mode):
        parser.error("--idle-seconds must be between 0 and 240 and requires a live key generation mode")
    if (args.aes_kat or live_mode) and not quartus_stp.is_file():
        parser.error(f"Quartus executable not found: {quartus_stp}")
    suite = "startup-hash-pcr-getrandom"
    if args.aes_kat:
        suite = "aes-256-cfb128-kat"
    if live_mode:
        suite = live_mode + "-generation"
    if args.reseed_run:
        suite = "getrandom-reseed-run"
    if args.pcr_extend:
        suite = "sha256-pcr-extend"

    with args.sof.open("rb") as image:
        sof_sha256 = file_digest(image, "sha256").hexdigest()
    evidence = {
        "utc": datetime.now(timezone.utc).isoformat(),
        "requested_adapter_serial": args.serial,
        "spi_mode": 0,
        "spi_hz": hz,
        "expected_sof_sha256": sof_sha256,
        "tester_sha256": sha256(Path(__file__).read_bytes()).hexdigest(),
        "suite": suite,
        "checks": {},
    }
    with args.output.open("x", encoding="utf-8") as report:
        try:
            with board_lock(), ExitStack() as clean:
                evidence["adapter"] = driver.find(args.serial)
                handle = HANDLE()
                driver.call("OpenEx", args.serial.encode("ascii"), 1, c.byref(handle))
                clean.callback(driver.call, "Close", handle)
                clean.callback(driver.call, "SetBitMode", handle, 0, 0)
                spi = Spi(driver, handle, hz)
                clean.callback(spi.pins, 0x18)
                spi.reset_tpm()
                tpm = Tpm(spi)
                if args.aes_kat:
                    aes_acceptance(tpm, evidence["checks"], quartus_stp)
                elif args.reseed_run:
                    reseed_acceptance(tpm, evidence["checks"])
                elif args.pcr_extend:
                    pcr_extend_acceptance(tpm, evidence["checks"])
                elif live_mode:
                    startup(tpm, evidence["checks"])
                    evidence["idle_seconds_after_startup"] = args.idle_seconds
                    time.sleep(args.idle_seconds)
                    aes_fixture_control(quartus_stp, live_mode, "DE25_PHASE_TWO_PASS " + live_mode, evidence["checks"])
                else:
                    acceptance(tpm, evidence["checks"])
        except (OSError, RuntimeError) as error:
            evidence.update(result="FAIL", error=str(error))
        else:
            evidence["result"] = "PASS"
        formatted = json.dumps(evidence, indent=2)
        report.write(formatted + "\n")
        print(formatted)
    return int(evidence["result"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
