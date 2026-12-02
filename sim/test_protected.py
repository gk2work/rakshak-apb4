"""Exercise every physical Q bit at each representative APB phase."""

import random

import cocotb

from test_baseline import RegisterModel, Requester, SEED


class ProtectedRequester(Requester):
    def __init__(self, dut):
        super().__init__(dut)
        self.repairs = 0
        self.injections = 0

    async def cycle(self, expected, site=None):
        self.dut.fault_mask.value = 0 if site is None else 1 << site
        await self.edge(expected)
        if site is not None:
            self.repairs = min(self.repairs + 1, 0xFFFFFFFF)
            self.injections += 1

    async def reset(self):
        self.dut.fault_mask.value = 0
        await super().reset()
        self.repairs = 0

    async def transfer(self, address, write=False, data=0, mask=0, protection=0,
                       setup_site=None, access_site=None):
        self.drive(True, False, address, write, data, mask, protection)
        await self.cycle((0, 0, 0), setup_site)
        self.drive(True, True, address, write, data, mask, protection)
        if not write and address in (8, 12):
            error = 0
            response = int(self.repairs != 0) if address == 8 else self.repairs
        else:
            error, response = self.model.transfer(address, write, data, mask)
        await self.cycle((1, error, response), access_site)
        self.checked += 1

    async def read_state(self):
        for address in (0, 4, 8, 12):
            await self.transfer(address)


@cocotb.test()
async def all_sites_and_phases(dut):
    apb = ProtectedRequester(dut)
    sites = len(dut.fault_mask)
    for site in range(sites):
        await apb.reset()
        # First eligible cycle after reset, including when all words are zero.
        apb.drive(False, False)
        await apb.cycle((0, 0, 0), site)
        await apb.read_state()

        mask = 0b0101
        await apb.transfer(0, True, 0xFE96DA15, mask, setup_site=site, access_site=site)
        # Consecutive upset across completion and the next, unselected cycle.
        apb.drive(False, True)
        await apb.cycle((0, 0, 0), site)
        await apb.read_state()

        await apb.transfer(4, True, 0xAA55AA55, 15, access_site=site)
        await apb.transfer(4, True, 0xAA55AA55, 15, access_site=site)
        await apb.transfer(0, True, 0xFEDCBA98, 0, access_site=site)
        await apb.transfer(4, True, 0xFEDCBA98, 1, access_site=site)
        await apb.transfer(0x80000000, access_site=site)
        for address in (0, 4, 8, 12):
            await apb.transfer(address, access_site=site)
        await apb.read_state()

        # Abort a pending transaction after an upset during Setup.
        apb.drive(True, False, 4, True, 0, 15)
        await apb.cycle((0, 0, 0), site)
        apb.drive(True, True, 4, True, 0, 15)
        await apb.reset()
        await apb.read_state()

    assert apb.injections == 14 * sites
    dut._log.info("Checked %d APB completions and %d injections across %d sites",
                  apb.checked, apb.injections, sites)


@cocotb.test()
async def matched_fault_free_traffic(dut):
    apb = ProtectedRequester(dut)
    await apb.reset()
    rng = random.Random(SEED)
    for _ in range(1024):
        address = rng.choice((0, 4, 8, 12, 2, 16, 0x10000000, rng.getrandbits(32)))
        write = bool(rng.getrandbits(1))
        await apb.transfer(address, write, rng.getrandbits(32),
                           rng.randrange(16) if write else 0, rng.randrange(8))
    await apb.read_state()
    assert apb.model != RegisterModel()
    dut._log.info("Checked %d fault-free APB completions with seed %d", apb.checked, SEED)
