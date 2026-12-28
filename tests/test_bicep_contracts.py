"""Zero-dependency contract tests for azure-alerts-bicep-kit.

Compiles main.bicep and example .bicepparam files via the Bicep CLI and verifies
structural, Azure Monitor platform, naming, placeholder, and documentation invariants.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import unittest


REPO_ROOT = Path(__file__).resolve().parent.parent

EXPECTED_API_VERSIONS = {
    "Microsoft.Insights/actionGroups": "2023-01-01",
    "Microsoft.Insights/metricAlerts": "2026-01-01",
    "Microsoft.Insights/scheduledQueryRules": "2026-03-01",
    "Microsoft.Insights/activityLogAlerts": "2026-01-01",
    "Microsoft.AlertsManagement/actionRules": "2021-08-08",
    "Microsoft.Insights/workbooks": "2023-06-01",
}

GLOBAL_RESOURCE_TYPES = {
    "Microsoft.Insights/actionGroups",
    "Microsoft.Insights/metricAlerts",
    "Microsoft.Insights/activityLogAlerts",
    "Microsoft.AlertsManagement/actionRules",
}

REQUIRED_RUNBOOKS = [
    "docs/runbooks/service-bus-dlq.md",
    "docs/runbooks/log-analytics-ingestion-spike.md",
    "docs/runbooks/container-apps-crash-loop.md",
    "docs/runbooks/cosmos-db-throttling.md",
]


def _parse_bicep_version(binary: str) -> tuple[int, ...]:
    proc = subprocess.run([binary, "--version"], capture_output=True, text=True, check=False)
    match = re.search(r"(\d+\.\d+\.\d+)", proc.stdout + proc.stderr)
    return tuple(int(part) for part in match.group(1).split(".")) if match else (0,)


def _bicep_cmd() -> list[str]:
    override = os.environ.get("BICEP_BIN")
    if override:
        return [override]

    candidates: list[str] = []
    on_path = shutil.which("bicep")
    if on_path:
        candidates.append(on_path)
    az_managed = Path.home() / ".azure" / "bin" / "bicep"
    if az_managed.is_file() and os.access(az_managed, os.X_OK):
        candidates.append(str(az_managed))

    if candidates:
        best = max(candidates, key=_parse_bicep_version)
        return [best]
    if shutil.which("az"):
        return ["az", "bicep"]
    raise RuntimeError("Neither 'bicep' nor 'az' CLI found in PATH.")


def _iter_resources(resources: dict | list):
    return resources.values() if isinstance(resources, dict) else resources


class BicepContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cmd = _bicep_cmd()
        proc = subprocess.run(
            [*cmd, "build", "main.bicep", "--stdout"],
            cwd=REPO_ROOT,
            check=True,
            capture_output=True,
            text=True,
        )
        cls.main_template = json.loads(proc.stdout)

    def test_language_version_is_2_0(self) -> None:
        self.assertEqual(self.main_template.get("languageVersion"), "2.0")

    def test_nested_deployment_names_bounded_to_64_chars(self) -> None:
        deployments = list(_iter_resources(self.main_template["resources"]))
        self.assertGreaterEqual(len(deployments), 15)
        for dep in deployments:
            self.assertEqual(dep["type"], "Microsoft.Resources/deployments")
            name_expr = dep["name"]
            self.assertIn("take(", name_expr, f"Unbounded deployment name: {name_expr}")
            self.assertIn(", 64)", name_expr, f"Deployment name not bounded to 64: {name_expr}")

    def test_action_group_short_name_prefix_bounded_to_8_chars(self) -> None:
        variables = self.main_template.get("variables", {})
        short_prefix = variables.get("shortPrefix", "")
        self.assertIn("take(", short_prefix)
        self.assertIn(", 8)", short_prefix)
        self.assertIn("crit", variables.get("criticalShortName", ""))
        self.assertIn("warn", variables.get("warningShortName", ""))

    def test_resource_api_versions_locations_and_lifecycle(self) -> None:
        seen_types: set[str] = set()
        spike_rule_found = False

        for dep in _iter_resources(self.main_template["resources"]):
            inner_tpl = dep["properties"]["template"]
            for resource in _iter_resources(inner_tpl["resources"]):
                rtype = resource["type"]
                seen_types.add(rtype)
                self.assertIn(rtype, EXPECTED_API_VERSIONS, f"Unexpected resource type: {rtype}")
                self.assertEqual(
                    resource["apiVersion"],
                    EXPECTED_API_VERSIONS[rtype],
                    f"API version mismatch for {rtype}",
                )

                location = resource.get("location")
                props = resource.get("properties", {})

                if rtype in GLOBAL_RESOURCE_TYPES:
                    self.assertEqual(location, "global", f"{rtype} must use location 'global'")
                elif rtype == "Microsoft.Insights/scheduledQueryRules":
                    self.assertEqual(location, "[variables('workspaceLocation')]")
                elif rtype == "Microsoft.Insights/workbooks":
                    self.assertEqual(location, "[parameters('location')]")

                if rtype == "Microsoft.Insights/metricAlerts":
                    self.assertIs(props.get("autoMitigate"), True)

                if rtype == "Microsoft.Insights/scheduledQueryRules":
                    self.assertIs(props.get("autoMitigate"), True)
                    self.assertIsNone(
                        props.get("muteActionsDuration"),
                        "muteActionsDuration must not be set when autoMitigate is true",
                    )
                    if props.get("overrideQueryTimeRange") == "P2D":
                        spike_rule_found = True

                if rtype == "Microsoft.AlertsManagement/actionRules":
                    actions = props.get("actions", [])
                    self.assertTrue(
                        any(a.get("actionType") == "RemoveAllActionGroups" for a in actions),
                        "Maintenance rule must suppress via RemoveAllActionGroups",
                    )

            for var_name, var_val in inner_tpl.get("variables", {}).items():
                if "Query" in var_name:
                    self.assertNotIn(
                        "${",
                        str(var_val),
                        f"Uninterpolated literal found in KQL variable {var_name}",
                    )

        self.assertEqual(seen_types, set(EXPECTED_API_VERSIONS.keys()))
        self.assertTrue(spike_rule_found, "Expected ingestion spike rule with overrideQueryTimeRange='P2D'")

    def test_example_bicepparam_files_compile_with_safe_placeholders(self) -> None:
        cmd = _bicep_cmd()
        uuid_re = re.compile(r"/subscriptions/([0-9a-fA-F-]{36})")
        email_re = re.compile(r"[\w.+-]+@([\w.-]+)")

        for param_file in ("examples/minimal.bicepparam", "examples/prod.bicepparam"):
            proc = subprocess.run(
                [*cmd, "build-params", param_file, "--stdout"],
                cwd=REPO_ROOT,
                check=True,
                capture_output=True,
                text=True,
            )
            payload = json.loads(proc.stdout)
            params_text = payload["parametersJson"]
            parsed_params = json.loads(params_text)
            self.assertIn("parameters", parsed_params)

            for sub_id in uuid_re.findall(params_text):
                self.assertEqual(
                    sub_id,
                    "00000000-0000-0000-0000-000000000000",
                    f"Non-placeholder subscription ID in {param_file}: {sub_id}",
                )

            for domain in email_re.findall(params_text):
                self.assertEqual(
                    domain,
                    "example.invalid",
                    f"Non-placeholder email domain in {param_file}: {domain}",
                )

    def test_workbook_json_is_valid(self) -> None:
        workbook_path = REPO_ROOT / "dashboards" / "alerts-overview.workbook.json"
        data = json.loads(workbook_path.read_text(encoding="utf-8"))
        self.assertEqual(data.get("version"), "Notebook/1.0")
        self.assertIsInstance(data.get("items"), list)
        self.assertGreaterEqual(len(data["items"]), 3)

    def test_runbooks_and_repo_hygiene_files_exist(self) -> None:
        readme_text = (REPO_ROOT / "README.md").read_text(encoding="utf-8")
        for runbook in REQUIRED_RUNBOOKS:
            self.assertTrue((REPO_ROOT / runbook).is_file(), f"Missing runbook: {runbook}")
            self.assertIn(runbook, readme_text, f"Runbook not linked in README.md: {runbook}")

        for required in ("LICENSE", "CHANGELOG.md", "ps-rule.yaml", ".github/dependabot.yml"):
            self.assertTrue((REPO_ROOT / required).is_file(), f"Missing repo file: {required}")


if __name__ == "__main__":
    unittest.main()
