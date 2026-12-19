"""Version Flutter Web script URLs before publishing to GitHub Pages."""

from hashlib import sha256
from pathlib import Path


def version_scripts(web: Path) -> None:
    # Version the entrypoint first so its new URL also changes the loader hash.
    for parent, reference, script in (
        ("flutter_bootstrap.js", '"mainJsPath":"main.dart.js"', "main.dart.js"),
        ("index.html", 'src="flutter_bootstrap.js"', "flutter_bootstrap.js"),
    ):
        path = web / parent
        source = path.read_text(encoding="utf-8")
        if source.count(reference) != 1:
            raise ValueError(f"Expected one {reference} in {path}")
        version = sha256((web / script).read_bytes()).hexdigest()[:16]
        stamped = reference.replace(script, f"{script}?v={version}")
        path.write_text(source.replace(reference, stamped), encoding="utf-8")


if __name__ == "__main__":
    version_scripts(Path("build/web"))
