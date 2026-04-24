# Olist E-Commerce SQL Analysis 🛒

## Overview
End-to-end SQL analysis on the [Olist Brazilian E-Commerce dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) using PostgreSQL.
19 queries answering real business questions across revenue, logistics, customer behavior, and seller performance.

---

## Tools & Concepts Used
- **PostgreSQL**
- **Window Functions** — ROW_NUMBER, RANK, DENSE_RANK, LAG
- **CTEs** — for cohort analysis, Pareto, seller scorecards
- **Aggregations** — GMV, freight %, rolling averages

---

## Key Business Questions Answered
| # | Question | Concept |
|---|----------|---------|
| 1 | Top 10 categories by revenue | GROUP BY, ORDER BY |
| 2 | Order volume per customer state | JOIN, aggregation |
| 3 | Average review score by category | Multi-table JOIN |
| 4 | Monthly GMV trend | Time series |
| 5 | Pareto — which categories = 80% of GMV? | CTE + Window Function |
| 6 | New vs returning customers per month | CTE + CASE WHEN |
| 7 | Seller scorecard — revenue + review quality | DENSE_RANK |
| 8 | Cohort GMV analysis | CTE + LAG |
| 9 | 7-day rolling average of daily orders | ROWS BETWEEN |
| 10 | MoM revenue growth % | LAG + NULLIF |

---

## Key Insight — Pareto Analysis
> **Just 17 out of 73 product categories drive 80% of Olist's GMV.**
> The #1 category — *beleza_saude* (Beauty & Health) — alone contributes **9.26%** of total platform revenue.
> This signals heavy concentration risk for the business.
> ![Pareto Analysis](pareto_result.png)

---

## Dataset
- Source: [Kaggle — Olist Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
- Tables used: `orders`, `order_items`, `products`, `customers`, `order_reviews`
