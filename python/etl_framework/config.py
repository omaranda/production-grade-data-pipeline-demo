"""
Configuration management for ETL pipelines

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
"""

import os
from typing import Any, Dict
from dotenv import load_dotenv


class Config:
    """Configuration management class"""

    def __init__(self, env_file: str = ".env"):
        """
        Initialize configuration.

        Args:
            env_file: Path to environment file
        """
        load_dotenv(env_file)

    @staticmethod
    def get(key: str, default: Any = None) -> Any:
        """
        Get configuration value from environment.

        Args:
            key: Configuration key
            default: Default value if key not found

        Returns:
            Configuration value
        """
        return os.getenv(key, default)

    @staticmethod
    def get_aws_config() -> Dict[str, str]:
        """
        Get AWS configuration.

        Returns:
            Dictionary with AWS configuration
        """
        return {
            "region": os.getenv("AWS_REGION", "us-east-1"),
            "profile": os.getenv("AWS_PROFILE", "default"),
        }

    @staticmethod
    def get_s3_config() -> Dict[str, str]:
        """
        Get S3 configuration.

        Returns:
            Dictionary with S3 configuration
        """
        env = os.getenv("ENVIRONMENT", "dev")
        prefix = os.getenv("S3_BUCKET_PREFIX", "de-portfolio")

        return {
            "raw_bucket": f"{prefix}-{env}-raw",
            "stage_bucket": f"{prefix}-{env}-stage",
            "curated_bucket": f"{prefix}-{env}-curated",
            "scripts_bucket": f"{prefix}-{env}-scripts",
        }

    @staticmethod
    def get_redshift_config() -> Dict[str, str]:
        """
        Get Redshift configuration.

        Returns:
            Dictionary with Redshift configuration
        """
        return {
            "cluster_id": os.getenv("REDSHIFT_CLUSTER_ID", ""),
            "database": os.getenv("REDSHIFT_DATABASE", "analytics"),
            "user": os.getenv("REDSHIFT_USER", "admin"),
            "password": os.getenv("REDSHIFT_PASSWORD", ""),
            "host": os.getenv("REDSHIFT_HOST", ""),
            "port": int(os.getenv("REDSHIFT_PORT", "5439")),
        }
