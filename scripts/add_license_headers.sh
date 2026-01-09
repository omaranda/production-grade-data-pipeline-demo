#!/usr/bin/env bash

##############################################################################
# Add License Headers Script
# Adds Apache 2.0 license headers to all source files
#
# Copyright 2024 Omar Miranda
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
##############################################################################

# Shell script license header
SHELL_LICENSE='# Copyright 2024 Omar Miranda
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.'

# Python license header
PYTHON_LICENSE='"""
Copyright 2024 Omar Miranda

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""'

# SQL license header
SQL_LICENSE='-- Copyright 2024 Omar Miranda
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.'

echo "Adding license headers to all source files..."
echo "This script prepares files for manual review."
echo "Files will be listed but not modified automatically."
echo ""

# Find all shell scripts
echo "Shell scripts (.sh):"
find scripts -name "*.sh" -not -name "add_license_headers.sh" | while read file; do
    if ! grep -q "Copyright 2024 Omar Miranda" "$file"; then
        echo "  - $file"
    fi
done

# Find all Python files
echo ""
echo "Python files (.py):"
find python etl -name "*.py" | while read file; do
    if ! grep -q "Copyright 2024 Omar Miranda" "$file"; then
        echo "  - $file"
    fi
done

# Find all SQL files
echo ""
echo "SQL files (.sql):"
find sql -name "*.sql" | while read file; do
    if ! grep -q "Copyright 2024 Omar Miranda" "$file"; then
        echo "  - $file"
    fi
done

echo ""
echo "Review complete. Files listed above need license headers added."
