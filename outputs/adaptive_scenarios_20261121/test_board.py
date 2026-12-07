"""Exercise the synthesizable board master against the real integrated cache."""
import run_scenarios as runner

if __name__ == '__main__':
    runner.FILES.append(runner.RTL / 'cache_board_stimulus.v')
    folder = runner.HERE / 'board_test'
    folder.mkdir(exist_ok=True)
    target = runner.compile_sim('tb_cache_board_stimulus', folder)
    print(runner.execute(target, folder))
    print(runner.execute(target, folder / 'injected_readback_fault', ['+FAULT']))
