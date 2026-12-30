import json
import os
from argparse import Namespace
from concurrent.futures import ProcessPoolExecutor
from multiprocessing import get_context
from types import SimpleNamespace

from sadaf.utils.material import get_colours_for_image
from sadaf.utils.paths import atomic_dump, scheme_data_dir, scheme_path
from sadaf.utils.scheme import (
    Scheme,
    get_scheme,
    get_scheme_flavours,
    get_scheme_modes,
    get_scheme_names,
    read_colours_from_file,
    scheme_variants,
)
from sadaf.utils.theme import apply_colours


class Set:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        scheme = get_scheme()

        if self.args.notify:
            scheme.notify = True

        if self.args.random:
            scheme.set_random()
            apply_colours()
        elif self.args.name or self.args.flavour or self.args.mode or self.args.variant:
            if self.args.name:
                scheme.name = self.args.name
            if self.args.flavour:
                scheme.flavour = self.args.flavour
            if self.args.mode:
                scheme.mode = self.args.mode
            if self.args.variant:
                scheme.variant = self.args.variant
            apply_colours()
        else:
            print("No args given. Use --name, --flavour, --mode, --variant or --random to set a scheme")


class Get:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        scheme = get_scheme()

        if self.args.name or self.args.flavour or self.args.mode or self.args.variant:
            if self.args.name:
                print(scheme.name)
            if self.args.flavour:
                print(scheme.flavour)
            if self.args.mode:
                print(scheme.mode)
            if self.args.variant:
                print(scheme.variant)
        else:
            print(scheme)


class List:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        multiple = [self.args.names, self.args.flavours, self.args.modes, self.args.variants].count(True) > 1

        if self.args.names or self.args.flavours or self.args.modes or self.args.variants:
            if self.args.names:
                if multiple:
                    print("Names:", *get_scheme_names())
                else:
                    print("\n".join(get_scheme_names()))
            if self.args.flavours:
                if multiple:
                    print("Flavours:", *get_scheme_flavours())
                else:
                    print("\n".join(get_scheme_flavours()))
            if self.args.modes:
                if multiple:
                    print("Modes:", *get_scheme_modes())
                else:
                    print("\n".join(get_scheme_modes()))
            if self.args.variants:
                if multiple:
                    print("Variants:", *scheme_variants)
                else:
                    print("\n".join(scheme_variants))
        else:
            current_scheme = get_scheme()
            schemes = {}
            for scheme in get_scheme_names():
                schemes[scheme] = {}
                for flavour in get_scheme_flavours(scheme):
                    s = Scheme(
                        {
                            "name": scheme,
                            "flavour": flavour,
                            "mode": current_scheme.mode,
                            "variant": current_scheme.variant,
                            "colours": current_scheme.colours,
                        }
                    )
                    modes = get_scheme_modes(scheme, flavour)
                    if s.mode not in modes:
                        s._mode = modes[0]
                    try:
                        s._update_colours()
                        schemes[scheme][flavour] = s.colours
                    except ValueError:
                        pass

            print(json.dumps(schemes))


def _colours_of(look: SimpleNamespace) -> dict[str, str] | None:
    try:
        return get_colours_for_image(scheme=look)
    except (OSError, ValueError):  # No wallpaper, or one without colours
        return None


class Previews:
    """Adds the colours of the other variants or flavours to scheme.json, for the swatches in Settings"""

    def __init__(self, args: Namespace) -> None:
        pass

    def run(self) -> None:
        scheme = get_scheme()
        data = {
            "name": scheme.name,
            "flavour": scheme.flavour,
            "mode": scheme.mode,
            "variant": scheme.variant,
            "colours": scheme.colours,
        }

        if scheme.name == "dynamic":
            others = [v for v in scheme_variants if v != scheme.variant]
            looks = [SimpleNamespace(name="dynamic", flavour=scheme.flavour, mode=scheme.mode, variant=v) for v in others]
            colours = data["variantColours"] = {scheme.variant: scheme.colours}
            # Each takes a while, so all at the same time
            with ProcessPoolExecutor(min(4, os.cpu_count() or 1), get_context("fork")) as pool:
                colours.update((v, found) for v, found in zip(others, pool.map(_colours_of, looks)) if found)
        else:
            colours = data["flavourColours"] = {}
            for flavour in get_scheme_flavours(scheme.name):
                modes = get_scheme_modes(scheme.name, flavour)
                if modes:
                    mode = scheme.mode if scheme.mode in modes else modes[0]
                    colours[flavour] = read_colours_from_file(scheme_data_dir / scheme.name / flavour / f"{mode}.txt")

        atomic_dump(scheme_path, data)
