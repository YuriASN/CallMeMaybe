#!/usr/bin/env python3
from sys import argv
from time import time
from . import function_finder as find
from .argument_parser import parse_files
from colorama import Fore, Style


if __name__ == "__main__":
    try:
        start = int(time())
        data = find.get_data(*parse_files(argv))
        res = find.run_prompts(*data)
        find.export_result(res, data[2])
        passed_time = int(time()) - start
        min = passed_time // 60
        seg = passed_time - (min * 60)
        print(f"\nRun time: {min} min {seg} seg.")
    except Exception as err:
        print(f"{Fore.RED}{err}{Style.RESET_ALL}")
