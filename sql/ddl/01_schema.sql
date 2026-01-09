-- ============================================================================
-- Schema Creation Script
-- Creates schemas for data warehouse
--
-- Copyright 2024 Omar Miranda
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
-- limitations under the License.
-- ============================================================================

-- Create main analytics schema
CREATE SCHEMA IF NOT EXISTS analytics;

-- Create staging schema for data loads
CREATE SCHEMA IF NOT EXISTS staging;

-- Set search path
SET search_path TO analytics;

-- Grant permissions (adjust as needed)
-- GRANT USAGE ON SCHEMA analytics TO analytics_user;
-- GRANT USAGE ON SCHEMA staging TO analytics_user;

COMMENT ON SCHEMA analytics IS 'Main analytics schema containing dimensions and facts';
COMMENT ON SCHEMA staging IS 'Staging schema for temporary data loads';
