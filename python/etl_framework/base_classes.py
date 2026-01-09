"""
Base classes for ETL components following best practices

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

from abc import ABC, abstractmethod
from typing import Any, Dict, List
import logging


class BaseExtractor(ABC):
    """
    Abstract base class for data extractors.

    All extractors should inherit from this class and implement
    the extract() method.
    """

    def __init__(self, config: Dict[str, Any]):
        """
        Initialize extractor with configuration.

        Args:
            config: Configuration dictionary
        """
        self.config = config
        self.logger = logging.getLogger(self.__class__.__name__)
        self.validate_config()

    @abstractmethod
    def extract(self) -> List[Dict[str, Any]]:
        """
        Extract data from source.

        Returns:
            List of records as dictionaries
        """
        pass

    def validate_config(self) -> None:
        """Validate that required configuration fields are present"""
        required_fields = self.get_required_config_fields()
        missing_fields = [f for f in required_fields if f not in self.config]

        if missing_fields:
            raise ValueError(
                f"Missing required configuration fields: {', '.join(missing_fields)}"
            )

    @abstractmethod
    def get_required_config_fields(self) -> List[str]:
        """
        Return list of required configuration field names.

        Returns:
            List of required field names
        """
        pass


class BaseTransformer(ABC):
    """
    Abstract base class for data transformers.

    All transformers should inherit from this class and implement
    the transform() method.
    """

    def __init__(self, config: Dict[str, Any] = None):
        """
        Initialize transformer with optional configuration.

        Args:
            config: Optional configuration dictionary
        """
        self.config = config or {}
        self.logger = logging.getLogger(self.__class__.__name__)

    @abstractmethod
    def transform(self, data: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
        """
        Transform data.

        Args:
            data: List of input records

        Returns:
            List of transformed records
        """
        pass

    def validate_output(self, data: List[Dict[str, Any]]) -> bool:
        """
        Validate transformed output (optional override).

        Args:
            data: Transformed data

        Returns:
            True if valid, False otherwise
        """
        return len(data) >= 0


class BaseLoader(ABC):
    """
    Abstract base class for data loaders.

    All loaders should inherit from this class and implement
    the load() method.
    """

    def __init__(self, config: Dict[str, Any]):
        """
        Initialize loader with configuration.

        Args:
            config: Configuration dictionary
        """
        self.config = config
        self.logger = logging.getLogger(self.__class__.__name__)
        self.validate_config()

    @abstractmethod
    def load(self, data: List[Dict[str, Any]]) -> None:
        """
        Load data to destination.

        Args:
            data: List of records to load
        """
        pass

    def validate_config(self) -> None:
        """Validate that required configuration fields are present"""
        required_fields = self.get_required_config_fields()
        missing_fields = [f for f in required_fields if f not in self.config]

        if missing_fields:
            raise ValueError(
                f"Missing required configuration fields: {', '.join(missing_fields)}"
            )

    @abstractmethod
    def get_required_config_fields(self) -> List[str]:
        """
        Return list of required configuration field names.

        Returns:
            List of required field names
        """
        pass
