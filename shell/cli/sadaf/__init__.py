from pathlib import Path


def main() -> None:
    from sadaf.parser import parse_args
    from sadaf.utils.io import log

    try:
        parser, args = parse_args()
        if args.version:
            print("sadaf", (Path(__file__).parents[2] / "VERSION").read_text().strip())
        elif "cls" in args:
            args.cls(args).run()
        else:
            parser.print_help()
    except KeyboardInterrupt:
        log("Exiting...")
