import os
import subprocess
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))

import RulePatches  # noqa: E402


REPOSITORY = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))


class RulePatchesTests(unittest.TestCase):
    def test_unsigned_device_patch_is_applied_only_during_context(self):
        rules_apple_path = os.path.join(REPOSITORY, RulePatches.RULES_APPLE_PATH)
        profile_partial = os.path.join(rules_apple_path, 'apple/internal/partials/provisioning_profile.bzl')

        with RulePatches.unsigned_device_profile_patch(True):
            with open(profile_partial, 'r') as source:
                self.assertIn('if allow_missing_profile:', source.read())

        self.assertEqual(
            subprocess.run(
                ['git', 'status', '--porcelain'],
                cwd=rules_apple_path,
                check=True,
                capture_output=True,
                text=True
            ).stdout,
            ''
        )

    def test_unsigned_device_patch_is_reverted_when_build_raises(self):
        rules_apple_path = os.path.join(REPOSITORY, RulePatches.RULES_APPLE_PATH)

        with self.assertRaises(RuntimeError):
            with RulePatches.unsigned_device_profile_patch(True):
                raise RuntimeError('Build failed')

        self.assertEqual(
            subprocess.run(
                ['git', 'status', '--porcelain'],
                cwd=rules_apple_path,
                check=True,
                capture_output=True,
                text=True
            ).stdout,
            ''
        )

    def test_unsigned_device_patch_is_pinned_and_applies(self):
        RulePatches.verify_unsigned_bundle_patch(REPOSITORY)
