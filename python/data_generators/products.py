#!/usr/bin/env python3
"""
Product Data Generator
Generates synthetic product catalog data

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
from datetime import datetime
from typing import List, Dict, Any
import random
from faker import Faker


class ProductGenerator:
    """Generate synthetic product catalog data"""

    CATEGORIES = {
        "Electronics": ["Laptop", "Smartphone", "Tablet", "Headphones", "Camera", "Smartwatch"],
        "Clothing": ["T-Shirt", "Jeans", "Jacket", "Dress", "Shoes", "Hat"],
        "Home & Kitchen": ["Blender", "Coffee Maker", "Cookware Set", "Vacuum", "Lamp"],
        "Books": ["Fiction", "Non-Fiction", "Textbook", "Comic", "Magazine"],
        "Sports & Outdoors": ["Yoga Mat", "Bicycle", "Tent", "Running Shoes", "Backpack"],
    }

    BRANDS = ["TechCorp", "StyleWear", "HomeEssentials", "ReadWell", "ActiveLife", "Generic"]

    def __init__(self, seed: int = 42):
        """
        Initialize product generator.

        Args:
            seed: Random seed for reproducibility
        """
        self.fake = Faker()
        Faker.seed(seed)
        random.seed(seed)

    def generate_product(self, product_id: int) -> Dict[str, Any]:
        """
        Generate a single product record.

        Args:
            product_id: Product ID

        Returns:
            Product record as dictionary
        """
        category = random.choice(list(self.CATEGORIES.keys()))
        product_type = random.choice(self.CATEGORIES[category])
        brand = random.choice(self.BRANDS)

        # Price varies by category
        if category == "Electronics":
            price = round(random.uniform(50, 2000), 2)
        elif category == "Clothing":
            price = round(random.uniform(20, 200), 2)
        elif category == "Home & Kitchen":
            price = round(random.uniform(30, 500), 2)
        elif category == "Books":
            price = round(random.uniform(10, 60), 2)
        else:  # Sports & Outdoors
            price = round(random.uniform(25, 400), 2)

        return {
            "product_id": f"PROD{product_id:08d}",
            "product_name": f"{brand} {product_type}",
            "category": category,
            "subcategory": product_type,
            "brand": brand,
            "price": price,
            "cost": round(price * random.uniform(0.3, 0.7), 2),
            "stock_quantity": random.randint(0, 1000),
            "supplier": self.fake.company(),
            "sku": f"SKU{random.randint(100000, 999999)}",
            "weight_lbs": round(random.uniform(0.1, 50), 2),
            "is_active": random.choice([True, True, True, True, False]),  # 80% active
            "rating": round(random.uniform(3.0, 5.0), 1),
            "created_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        }

    def generate_products(self, count: int) -> List[Dict[str, Any]]:
        """
        Generate multiple product records.

        Args:
            count: Number of products to generate

        Returns:
            List of product records
        """
        return [self.generate_product(i + 1) for i in range(count)]

    def save_to_csv(self, products: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save products to CSV file.

        Args:
            products: List of product records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w", newline="") as f:
            if products:
                writer = csv.DictWriter(f, fieldnames=products[0].keys())
                writer.writeheader()
                writer.writerows(products)

        print(f"Saved {len(products)} products to {filepath}")

    def save_to_json(self, products: List[Dict[str, Any]], filepath: str) -> None:
        """
        Save products to JSON file.

        Args:
            products: List of product records
            filepath: Output file path
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        with open(filepath, "w") as f:
            json.dump(products, f, indent=2)

        print(f"Saved {len(products)} products to {filepath}")


def main():
    """Main function for CLI usage"""
    parser = argparse.ArgumentParser(description="Generate synthetic product data")
    parser.add_argument(
        "--records", type=int, default=500, help="Number of product records"
    )
    parser.add_argument(
        "--output", type=str, default="data/raw/products/", help="Output directory"
    )
    parser.add_argument(
        "--format", type=str, default="csv", choices=["csv", "json"], help="Output format"
    )
    parser.add_argument("--seed", type=int, default=42, help="Random seed")

    args = parser.parse_args()

    # Generate products
    generator = ProductGenerator(seed=args.seed)
    products = generator.generate_products(args.records)

    # Save to file
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    if args.format == "csv":
        filepath = os.path.join(args.output, f"products_{timestamp}.csv")
        generator.save_to_csv(products, filepath)
    else:
        filepath = os.path.join(args.output, f"products_{timestamp}.json")
        generator.save_to_json(products, filepath)

    print(f"Generated {args.records} product records")


if __name__ == "__main__":
    main()
