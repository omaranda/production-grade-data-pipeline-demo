#!/usr/bin/env python3
"""
Transaction Data Generator
Generates synthetic e-commerce transaction data with realistic patterns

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


class TransactionGenerator:
    """Generate synthetic transaction data"""

    PAYMENT_METHODS = ["Credit Card", "Debit Card", "PayPal", "Apple Pay", "Google Pay"]
    STATUSES = ["Completed", "Completed", "Completed", "Pending", "Cancelled"]  # 60% completed

    def __init__(self, num_customers: int = 10000, num_products: int = 500, seed: int = 42):
        """
        Initialize transaction generator.

        Args:
            num_customers: Total number of customers for ID generation
            num_products: Total number of products for ID generation
            seed: Random seed for reproducibility
        """
        self.num_customers = num_customers
        self.num_products = num_products
        self.fake = Faker()
        Faker.seed(seed)
        random.seed(seed)

    def generate_transaction(self, transaction_id: int, base_date: datetime = None) -> Dict[str, Any]:
        """
        Generate a single transaction record.

        Args:
            transaction_id: Transaction ID
            base_date: Base date for transaction (defaults to random in last 90 days)

        Returns:
            Transaction record as dictionary
        """
        if base_date is None:
            # Random date within last 90 days
            days_ago = random.randint(0, 90)
            base_date = datetime.now() - timedelta(days=days_ago)

        # Add time of day with realistic patterns (peak hours: 10am-2pm, 6pm-9pm)
        hour = random.choices(
            range(24),
            weights=[1, 1, 1, 1, 1, 2, 3, 4, 5, 6, 6, 6, 5, 4, 3, 2, 3, 4, 5, 6, 5, 4, 3, 2],
            k=1
        )[0]
        minute = random.randint(0, 59)
        second = random.randint(0, 59)

        order_timestamp = base_date.replace(hour=hour, minute=minute, second=second)

        # Generate customer and product IDs
        customer_id = f"CUST{random.randint(1, self.num_customers):08d}"
        product_id = f"PROD{random.randint(1, self.num_products):08d}"

        # Generate pricing
        quantity = random.choices([1, 2, 3, 4, 5], weights=[50, 25, 15, 7, 3], k=1)[0]
        unit_price = round(random.uniform(10, 500), 2)
        order_amount = round(quantity * unit_price, 2)
        discount_amount = round(order_amount * random.choice([0, 0, 0, 0.05, 0.10, 0.15, 0.20]), 2)
        tax_amount = round((order_amount - discount_amount) * 0.08, 2)
        net_amount = round(order_amount - discount_amount + tax_amount, 2)

        status = random.choice(self.STATUSES)

        return {
            "order_id": f"ORD{transaction_id:010d}",
            "customer_id": customer_id,
            "product_id": product_id,
            "order_timestamp": order_timestamp.strftime("%Y-%m-%d %H:%M:%S"),
            "order_date": order_timestamp.strftime("%Y-%m-%d"),
            "quantity": quantity,
            "unit_price": unit_price,
            "order_amount": order_amount,
            "discount_amount": discount_amount,
            "tax_amount": tax_amount,
            "net_amount": net_amount,
            "payment_method": random.choice(self.PAYMENT_METHODS),
            "status": status,
            "shipping_address": self.fake.address().replace("\n", ", "),
            "created_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        }

    def generate_transactions(self, count: int) -> List[Dict[str, Any]]:
        """
        Generate multiple transaction records with realistic time distribution.

        Args:
            count: Number of transactions to generate

        Returns:
            List of transaction records
        """
        transactions = []

        # Generate transactions across date range
        for i in range(count):
            transaction = self.generate_transaction(i + 1)
            transactions.append(transaction)

        # Sort by timestamp
        transactions.sort(key=lambda x: x["order_timestamp"])

        return transactions

    def save_to_csv(self, transactions: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save transactions to CSV file.

        Args:
            transactions: List of transaction records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w", newline="") as f:
            if transactions:
                writer = csv.DictWriter(f, fieldnames=transactions[0].keys())
                writer.writeheader()
                writer.writerows(transactions)

        print(f"Saved {len(transactions)} transactions to {filepath}")

    def save_to_json(self, transactions: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save transactions to JSON file.

        Args:
            transactions: List of transaction records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w") as f:
            json.dump(transactions, f, indent=2)

        print(f"Saved {len(transactions)} transactions to {filepath}")


def main():
    """Main function for CLI usage"""
    parser = argparse.ArgumentParser(description="Generate synthetic transaction data")
    parser.add_argument(
        "--records", type=int, default=50000, help="Number of transaction records"
    )
    parser.add_argument(
        "--output", type=str, default="data/raw/transactions/", help="Output directory"
    )
    parser.add_argument(
        "--format", type=str, default="csv", choices=["csv", "json"], help="Output format"
    )
    parser.add_argument("--customers", type=int, default=10000, help="Total number of customers")
    parser.add_argument("--products", type=int, default=500, help="Total number of products")
    parser.add_argument("--seed", type=int, default=42, help="Random seed")

    args = parser.parse_args()

    # Generate transactions
    generator = TransactionGenerator(
        num_customers=args.customers,
        num_products=args.products,
        seed=args.seed
    )
    transactions = generator.generate_transactions(args.records)

    # Save to file
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    if args.format == "csv":
        filepath = os.path.join(args.output, f"transactions_{timestamp}.csv")
        generator.save_to_csv(transactions, filepath)
    else:
        filepath = os.path.join(args.output, f"transactions_{timestamp}.json")
        generator.save_to_json(transactions, filepath)

    print(f"Generated {args.records} transaction records")
    print(f"Date range: {transactions[0]['order_date']} to {transactions[-1]['order_date']}")


if __name__ == "__main__":
    main()
