import os
import subprocess
from contextlib import contextmanager


RULES_APPLE_REVISION = '485016eb5b0948cc17307064e7977a6d68e94046'
RULES_APPLE_PATH = 'build-system/bazel-rules/rules_apple'
UNSIGNED_BUNDLE_PATCH = 'build-system/bazel-patches/rules-apple-unsigned-device-bundles.patch'


def verify_unsigned_bundle_patch(repository_root):
    rules_apple_path = os.path.join(repository_root, RULES_APPLE_PATH)
    revision = subprocess.run(
        ['git', 'rev-parse', 'HEAD'],
        cwd=rules_apple_path,
        check=True,
        capture_output=True,
        text=True
    ).stdout.strip()
    if revision != RULES_APPLE_REVISION:
        raise RuntimeError(
            'The unsigned-device patch is pinned to rules_apple revision {}; found {}.'.format(
                RULES_APPLE_REVISION,
                revision
            )
        )

    status = subprocess.run(
        ['git', 'status', '--porcelain'],
        cwd=rules_apple_path,
        check=True,
        capture_output=True,
        text=True
    ).stdout
    if status:
        raise RuntimeError('Refusing to patch a dirty rules_apple submodule.')

    patch_path = os.path.join(repository_root, UNSIGNED_BUNDLE_PATCH)
    subprocess.run(
        ['git', 'apply', '--check', patch_path],
        cwd=rules_apple_path,
        check=True,
        capture_output=True,
        text=True
    )


@contextmanager
def unsigned_device_profile_patch(enabled):
    if not enabled:
        yield
        return

    repository_root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    rules_apple_path = os.path.join(repository_root, RULES_APPLE_PATH)
    patch_path = os.path.join(repository_root, UNSIGNED_BUNDLE_PATCH)
    verify_unsigned_bundle_patch(repository_root)
    subprocess.run(
        ['git', 'apply', patch_path],
        cwd=rules_apple_path,
        check=True
    )
    try:
        yield
    finally:
        subprocess.run(
            ['git', 'apply', '--reverse', patch_path],
            cwd=rules_apple_path,
            check=True
        )
