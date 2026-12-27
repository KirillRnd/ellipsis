"""Small, read-only by default entry point for Ellipse development."""
import argparse
import sys

from qa import checks, gd_lookup, play, references, scene_lookup, usage


def main():
    parser = argparse.ArgumentParser(description="Эллипс · навигация и целевые проверки")
    commands = parser.add_subparsers(dest="command", required=True)
    for module in (gd_lookup, scene_lookup, checks, play, references, usage):
        module.add_commands(commands)
    args = parser.parse_args()
    try:
        return args.run(args)
    except (ValueError, OSError) as exc:
        print(f"Ошибка: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        if not stream.isatty():
            stream.reconfigure(encoding="utf-8")
    raise SystemExit(main())
