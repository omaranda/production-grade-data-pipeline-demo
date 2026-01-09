#!/usr/bin/env python3
"""
Customer Data Generator
Generates synthetic customer data with realistic attributes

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

import argparse
import csv
import json
import os
from datetime import datetime, timedelta
from typing import List, Dict, Any
import random
from faker import Faker


class CustomerGenerator:
    """Generate synthetic customer data"""

    def __init__(self, seed: int = 42):
        """
        Initialize customer generator.

        Args:
            seed: Random seed for reproducibility
        """
        self.fake = Faker()
        Faker.seed(seed)
        random.seed(seed)

    def generate_customer(self, customer_id: int) -> Dict[str, Any]:
        """
        Generate a single customer record.

        Args:
            customer_id: Customer ID

        Returns:
            Customer record as dictionary
        """
        signup_date = self.fake.date_between(
            start_date="-3y", end_date="today"
        )

        return {
            "customer_id": f"CUST{customer_id:08d}",
            "customer_name": self.fake.name(),
            "email": self.fake.email(),
            "phone": self.fake.phone_number(),
            "address": self.fake.street_address(),
            "city": self.fake.city(),
            "state": self.fake.state_abbr(),
            "zip_code": self.fake.zipcode(),
            "country": "USA",
            "signup_date": signup_date.strftime("%Y-%m-%d"),
            "customer_segment": random.choice(["Premium", "Standard", "Basic"]),
            "lifetime_value": round(random.uniform(100, 10000), 2),
            "is_active": random.choice([True, True, True, False]),  # 75% active
            "created_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        }

    def generate_customers(self, count: int) -> List[Dict[str, Any]]:
        """
        Generate multiple customer records.

        Args:
            count: Number of customers to generate

        Returns:
            List of customer records
        """
        return [self.generate_customer(i + 1) for i in range(count)]

    def save_to_csv(self, customers: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save customers to CSV file.

        Args:
            customers: List of customer records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w", newline="") as f:
            if customers:
                writer = csv.DictWriter(f, fieldnames=customers[0].keys())
                writer.writeheader()
                writer.writerows(customers)

        print(f"Saved {len(customers)} customers to {filepath}")

    def save_to_json(self, customers: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save customers to JSON file.

        Args:
            customers: List of customer records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w") as f:
            json.dump(customers, f, indent=2)

        print(f"Saved {len(customers)} customers to {filepath}")


def main():
    """Main function for CLI usage"""
    parser = argparse.ArgumentParser(description="Generate synthetic customer data")
    parser.add_argument(
        "--records", type=int, default=10000, help="Number of customer records"
    )
    parser.add_argument(
        "--output", type=str, default="data/raw/customers/", help="Output directory"
    )
    parser.add_argument(
        "--format", type=str, default="csv", choices=["csv", "json"], help="Output format"
    )
    parser.add_argument("--seed", type=int, default=42, help="Random seed")

    args = parser.parse_args()

    # Generate customers
    generator = CustomerGenerator(seed=args.seed)
    customers = generator.generate_customers(args.records)

    # Save to file
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    if args.format == "csv":
        filepath = os.path.join(args.output, f"customers_{timestamp}.csv")
        generator.save_to_csv(customers, filepath)
    else:
        filepath = os.path.join(args.output, f"customers_{timestamp}.json")
        generator.save_to_json(customers, filepath)

    print(f"Generated {args.records} customer records")


if __name__ == "__main__":
    main()
