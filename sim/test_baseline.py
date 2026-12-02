"""Directed and seeded APB4 checks using a transaction-level scoreboard."""

import random
from dataclasses import dataclass, field

import cocotb
from cocotb.triggers import Timer


SEED = 20261201


@dataclass
class RegisterModel:
    scratch: bytearray = field(default_factory=lambda: bytearray(4))
    events: int = 0

    def transfer(self, address, write, data, strobes):
        if not write:
            values = {0: int.from_bytes(self.scratch, "little"), 4: self.events, 8: 0, 12: 0}
            return int(address not in values), values.get(address, 0)
        if address == 0:
            for lane, byte in enumerate(data.to_bytes(4, "little")):
                if (strobes >> lane) & 1:
                    self.scratch[lane] = byte
            return 0, 0
        if address == 4 and strobes == 15:
            self.events = (self.events + 1) % (2**32)
            return 0, 0
        return 1, 0


class Requester:
    def __init__(self, dut):
        self.dut = dut
        self.model = RegisterModel()
        self.checked = 0
        dut.PCLK.value = 0
        dut.PRESETn.value = 0
        self.drive(False, False)

    def drive(self, select, enable, address=0, write=False, data=0, mask=0, protection=0):
        for name, value in zip(
            ("PSEL", "PENABLE", "PADDR", "PWRITE", "PWDATA", "PSTRB", "PPROT"),
            (select, enable, address, write, data, mask, protection),
        ):
            getattr(self.dut, name).value = int(value)

    async def edge(self, expected):
        await Timer(5, unit="ns")
        observed = tuple(int(signal.value) for signal in (
            self.dut.PREADY, self.dut.PSLVERR, self.dut.PRDATA
        ))
        assert observed == expected, (observed, expected)
        self.dut.PCLK.value = 1
        await Timer(5, unit="ns")
        self.dut.PCLK.value = 0

    async def reset(self):
        self.dut.PRESETn.value = 0
        await self.edge((0, 0, 0))
        self.model = RegisterModel()
        self.dut.PRESETn.value = 1

    async def transfer(self, address, write=False, data=0, mask=0, protection=0):
        self.drive(True, False, address, write, data, mask, protection)
        await self.edge((0, 0, 0))
        self.drive(True, True, address, write, data, mask, protection)
        error, response = self.model.transfer(address, write, data, mask)
        await self.edge((1, error, response))
        self.checked += 1


@cocotb.test()
async def map_reset_and_traffic(dut):
    apb = Requester(dut)
    await apb.reset()
    for address in (0, 4, 8, 12, 1, 16, 0x80000000, 0xFFFFFFFC):
        await apb.transfer(address)
    for mask in range(16):
        await apb.transfer(0, True, 0xFEDCBA98 ^ (mask * 0x01010101), mask)
        await apb.transfer(0)
        await apb.transfer(4, True, 0xDEADBEEF, mask)
        await apb.transfer(4)
    # Identical writes on adjacent Setup/Access pairs are distinct events.
    await apb.transfer(4, True, 0xFF, 15)
    await apb.transfer(4, True, 0xFF, 15)
    await apb.transfer(4)
    for address in (8, 12, 1, 0x80000000):
        await apb.transfer(address, True, 0xFFFFFFFF, 15)
    apb.drive(False, True)
    await apb.edge((0, 0, 0))

    # Abort after Setup and keep the Access inputs selected during reset.
    apb.drive(True, False, 4, True, 0x99, 15)
    await apb.edge((0, 0, 0))
    apb.drive(True, True, 4, True, 0x99, 15)
    await apb.reset()
    await apb.transfer(4)
    await apb.transfer(0)

    rng = random.Random(SEED)
    for _ in range(1024):
        address = rng.choice((0, 4, 8, 12, 2, 16, 0x10000000, rng.getrandbits(32)))
        write = bool(rng.getrandbits(1))
        await apb.transfer(address, write, rng.getrandbits(32),
                           rng.randrange(16) if write else 0, rng.randrange(8))
    for address in (0, 4, 8, 12):
        await apb.transfer(address)
    dut._log.info("Checked %d APB completions with seed %d", apb.checked, SEED)


@cocotb.test()
async def counter_wrap_from_preloaded_state(dut):
    apb = Requester(dut)
    await apb.reset()
    # Seed a high reachable state by backdoor to avoid 2**32 APB transfers.
    dut.event_count.value = 0xFFFFFFFF
    apb.model.events = 0xFFFFFFFF
    await apb.transfer(4)
    await apb.transfer(4, True, 0, 15)
    await apb.transfer(4)
