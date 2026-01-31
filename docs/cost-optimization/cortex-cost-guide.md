# Snowflake Cortex AI - Cost Optimization Guide

**Author:** Ram Marapally (https://github.com/rammarapally)

## Table of Contents

1. [Cost Structure Overview](#cost-structure-overview)
2. [Pricing by Function](#pricing-by-function)
3. [Cost Calculation Examples](#cost-calculation-examples)
4. [Optimization Strategies](#optimization-strategies)
5. [Monitoring and Budgeting](#monitoring-and-budgeting)
6. [Real-World Cost Scenarios](#real-world-cost-scenarios)

---

## Cost Structure Overview

### Cortex AI Pricing Model

Snowflake Cortex AI functions are billed based on the number of rows processed, not API calls or execution time. The cost structure is:

- **Processing Model**: Per-row billing
- **Billing Unit**: Credits (1 credit = $4 USD for on-demand, variable for pre-purchased)
- **Base Rate**: Varies by function complexity (0.0000015 - 0.0000030 credits per row)

### Key Pricing Factors

1. **Function Type** - Different functions have different costs
2. **Data Volume** - Number of rows processed
3. **Text Length** - Longer text can require more processing
4. **Language** - Non-English text may have different pricing
5. **Warehouse Size** - Affects total execution time, not per-row cost

---

## Pricing by Function

### Cost Comparison Table

| Function | Cost per Row | Cost per 1M Rows | Notes |
|----------|---|---|---|
| SENTIMENT() | $0.000006 | $6 | Language-agnostic, fast |
| CLASSIFY_TEXT() | $0.000006 | $6 | Simple classification |
| TRANSLATE() | $0.000006 | $6 | Multi-language support |
| SUMMARIZE() | $0.000012 | $12 | Most expensive, higher complexity |
| EXTRACT_ANSWER() | $0.000012 | $12 | Question-answering capability |

### Function-Specific Considerations

#### SENTIMENT()
```
Cost: $0.000006 per row ($6 per 1M rows)
Characteristics:
- Fastest function
- Works with short and long text
- Minimal overhead
- Best for high-volume processing
```

**Cost Example:**
```sql
-- Processing 5 million customer reviews
SELECT COUNT(*) as total_reviews
FROM customer_reviews;
-- Result: 5,000,000 reviews
-- Cost: 5,000,000 * 0.000006 = $30.00
```

#### CLASSIFY_TEXT()
```
Cost: $0.000006 per row ($6 per 1M rows)
Characteristics:
- Similar cost to SENTIMENT()
- Dynamic category definition
- Good for routing and categorization
```

**Cost Example:**
```sql
-- Classifying 10 million support tickets
SELECT COUNT(*) as total_tickets
FROM support_tickets;
-- Result: 10,000,000 tickets
-- Cost: 10,000,000 * 0.000006 = $60.00
```

#### SUMMARIZE()
```
Cost: $0.000012 per row ($12 per 1M rows)
Characteristics:
- 2x cost of SENTIMENT/CLASSIFY_TEXT
- More computationally intensive
- Process selectively
- Cache results when possible
```

**Cost Example:**
```sql
-- Summarizing 2 million documents
SELECT COUNT(*) as total_documents
FROM documents
WHERE content_length > 500;  -- Process only substantial documents
-- Result: 2,000,000 documents
-- Cost: 2,000,000 * 0.000012 = $24.00
```

#### EXTRACT_ANSWER()
```
Cost: $0.000012 per row ($12 per 1M rows)
Characteristics:
- Same as SUMMARIZE()
- Complex question-answering
- Best for knowledge extraction
```

#### TRANSLATE()
```
Cost: $0.000006 per row ($6 per 1M rows)
Characteristics:
- Same cost as SENTIMENT
- Language pair doesn't affect cost
- Good for multilingual pipelines
```

---

## Cost Calculation Examples

### Example 1: Sentiment Analysis Pipeline

**Scenario:** Analyze 50 million customer reviews monthly

```sql
-- Calculate cost
SELECT
    'Sentiment Analysis' as operation,
    50000000 as total_rows,
    0.000006 as cost_per_row,
    50000000 * 0.000006 as total_cost_usd,
    (50000000 * 0.000006) / 4 as credits_consumed,
    'Monthly' as frequency
FROM DUAL;

-- Output:
-- operation: Sentiment Analysis
-- total_rows: 50,000,000
-- cost_per_row: 0.000006
-- total_cost_usd: 300.00
-- credits_consumed: 75
-- frequency: Monthly
```

### Example 2: Multi-Function Pipeline

**Scenario:** Process documents with classification, summarization, and sentiment

```sql
-- Combined cost calculation
WITH pipeline_costs AS (
    SELECT 'Classification' as operation, 1000000 as rows, 0.000006 as cost_per_row
    UNION ALL
    SELECT 'Summarization', 500000, 0.000012
    UNION ALL
    SELECT 'Sentiment', 1000000, 0.000006
)
SELECT
    operation,
    rows,
    cost_per_row,
    rows * cost_per_row as operation_cost,
    SUM(rows * cost_per_row) OVER () as total_pipeline_cost
FROM pipeline_costs;

-- Output:
-- Classification: 1,000,000 rows × $0.000006 = $6.00
-- Summarization: 500,000 rows × $0.000012 = $6.00
-- Sentiment: 1,000,000 rows × $0.000006 = $6.00
-- Total Pipeline Cost: $18.00 (per execution)
```

### Example 3: Scale Modeling

```sql
-- Forecast costs for different volumes
WITH volume_scenarios AS (
    SELECT 100000 as daily_rows, 'Low Volume' as scenario
    UNION ALL
    SELECT 1000000, 'Medium Volume'
    UNION ALL
    SELECT 10000000, 'High Volume'
    UNION ALL
    SELECT 50000000, 'Enterprise Volume'
)
SELECT
    scenario,
    daily_rows,
    daily_rows * 0.000006 as daily_cost_usd,
    ROUND(daily_rows * 0.000006 * 30, 2) as monthly_cost_usd,
    ROUND(daily_rows * 0.000006 * 365, 2) as annual_cost_usd
FROM volume_scenarios
ORDER BY daily_rows;

-- Output:
-- Low Volume: $0.60/day, $18/month, $219/year
-- Medium Volume: $6.00/day, $180/month, $2,190/year
-- High Volume: $60.00/day, $1,800/month, $21,900/year
-- Enterprise Volume: $300.00/day, $9,000/month, $109,500/year
```

---

## Optimization Strategies

### 1. Selective Processing

**Filter Before Processing:**

```sql
-- INEFFICIENT: Process all data, then filter
INSERT INTO sentiment_results
SELECT
    review_id,
    SENTIMENT(review_text) as sentiment
FROM all_reviews;  -- Process 10M rows

-- EFFICIENT: Filter first, then process
INSERT INTO sentiment_results
SELECT
    review_id,
    SENTIMENT(review_text) as sentiment
FROM all_reviews
WHERE created_date >= CURRENT_DATE - INTERVAL '7 days'  -- Only 100K rows
    AND LENGTH(TRIM(review_text)) > 20;                 -- Quality filter

-- Cost Savings: 99% reduction (from 10M to 100K rows)
-- Savings: $60 - $0.60 = $59.40
```

### 2. Sampling for Analysis

**Use Sampling for Exploratory Work:**

```sql
-- Full analysis: 1M rows × $0.000006 = $6
SELECT
    SENTIMENT(text) as sentiment,
    COUNT(*) as count
FROM customer_reviews
GROUP BY SENTIMENT(text);

-- Sampled analysis: 10K rows × $0.000006 = $0.06
SELECT
    SENTIMENT(text) as sentiment,
    COUNT(*) as count
FROM customer_reviews SAMPLE (1)  -- 1% sample
GROUP BY SENTIMENT(text);

-- Cost Savings: 99% (from $6 to $0.06)
-- Accuracy trade-off: ~2-3% margin of error with 1% sample
```

**Sampling Strategy Table:**

| Sample Size | Accuracy | Cost | Use Case |
|---|---|---|---|
| 0.1% | ±5% margin | 0.1x cost | Exploration, testing |
| 1% | ±2% margin | x cost | Development, prototyping |
| 5% | ±1% margin | 5x cost | Validation, benchmarking |
| 100% | Exact | 100x cost | Production reporting |

### 3. Batch Processing During Off-Peak Hours

**Schedule Processing for Cost-Effective Hours:**

```sql
-- Create scheduled task for off-peak processing
CREATE OR REPLACE TASK sentiment_batch_task
    WAREHOUSE = analysis_warehouse
    SCHEDULE = 'USING CRON 0 2 * * * America/Los_Angeles'  -- 2 AM
    SUSPEND_TASK_AFTER_NUM_FAILURES = 3
AS
    CALL analyze_sentiment_batch(100000);

-- Monitor task history
SELECT
    name,
    scheduled_time,
    completed_time,
    state,
    return_value
FROM TABLE(information_schema.task_history())
WHERE name = 'SENTIMENT_BATCH_TASK'
ORDER BY scheduled_time DESC
LIMIT 10;

-- Cost Benefit:
-- - Lower warehouse contention
-- - Potential for per-second billing savings
-- - More predictable budget
```

### 4. Materialized Views and Caching

**Cache Frequently Used Results:**

```sql
-- Create materialized view for common queries
CREATE OR REPLACE MATERIALIZED VIEW sentiment_cache AS
SELECT
    product_id,
    ROUND(AVG(SENTIMENT(review_text)), 3) as avg_sentiment,
    COUNT(*) as review_count,
    CURRENT_TIMESTAMP() as cached_at
FROM customer_reviews
GROUP BY product_id;

-- Query cached view (no Cortex AI cost!)
SELECT
    product_id,
    avg_sentiment,
    review_count
FROM sentiment_cache
WHERE avg_sentiment > 0.5;

-- Cost Savings:
-- - First calculation: 5M rows × $0.000006 = $30
-- - Subsequent queries: $0 (cached result)
-- - Refresh every 24 hours: $30/day
-- - vs. 5 queries/day without cache: $150/day
-- - Savings: 80% ($120/day)
```

**Cache Refresh Strategy:**

```sql
-- Refresh cache during off-peak hours
CREATE OR REPLACE TASK refresh_sentiment_cache
    WAREHOUSE = cache_warehouse
    SCHEDULE = 'USING CRON 0 3 * * * America/Los_Angeles'  -- 3 AM
AS
    ALTER MATERIALIZED VIEW sentiment_cache REFRESH;

-- Selective refresh (incremental)
CREATE OR REPLACE PROCEDURE incremental_cache_refresh()
RETURNS TABLE (updated_products INT)
LANGUAGE SQL
AS
$$
    -- Only refresh for products with new reviews
    INSERT OR REPLACE INTO sentiment_cache
    SELECT
        product_id,
        ROUND(AVG(SENTIMENT(review_text)), 3),
        COUNT(*),
        CURRENT_TIMESTAMP()
    FROM customer_reviews
    WHERE product_id IN (
        SELECT product_id FROM customer_reviews
        WHERE created_date > (
            SELECT MAX(cached_at) FROM sentiment_cache
        )
    );
$$;
```

### 5. Incremental Processing

**Process Only New Data:**

```sql
-- Track last processed record
CREATE OR REPLACE TABLE processing_state (
    process_name VARCHAR,
    last_processed_id INT,
    last_processed_date TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

-- Process only new records
CREATE OR REPLACE PROCEDURE process_new_reviews()
RETURNS TABLE (processed_count INT, cost_usd DECIMAL)
LANGUAGE SQL
AS
$$
DECLARE
    v_last_id INT;
    v_processed_count INT;
BEGIN
    SET v_last_id = (
        SELECT COALESCE(last_processed_id, 0)
        FROM processing_state
        WHERE process_name = 'review_sentiment'
    );

    INSERT INTO sentiment_results
    SELECT
        review_id,
        SENTIMENT(review_text) as sentiment
    FROM customer_reviews
    WHERE review_id > v_last_id;

    SET v_processed_count = ROW_COUNT();

    -- Update state
    UPDATE processing_state
    SET
        last_processed_id = (SELECT MAX(review_id) FROM sentiment_results),
        last_processed_date = CURRENT_TIMESTAMP()
    WHERE process_name = 'review_sentiment';

    RETURN TABLE (
        SELECT v_processed_count, v_processed_count * 0.000006
    );
END
$$;

-- Cost Comparison:
-- Reprocessing all data: 10M rows × $0.000006 = $60/day
-- Processing only new (100K new rows): 100K × $0.000006 = $0.60/day
-- Savings: 99% ($59.40/day)
```

### 6. Smarter Summarization

**Summarize Only When Necessary:**

```sql
-- Only summarize documents above minimum size
SELECT
    document_id,
    document_title,
    CASE
        WHEN LENGTH(content) > 5000 THEN SUMMARIZE(content)
        WHEN LENGTH(content) > 1000 THEN SUBSTRING(content, 1, FLOOR(LENGTH(content) / 3))
        ELSE content  -- Too short to summarize
    END as summary,
    CASE
        WHEN LENGTH(content) > 5000 THEN 'AI_SUMMARIZED'
        WHEN LENGTH(content) > 1000 THEN 'EXTRACTED'
        ELSE 'ORIGINAL'
    END as summary_type
FROM documents;

-- Cost Optimization:
-- Documents > 5000 chars (60%): Use SUMMARIZE @ $0.000012 = $0.000007/doc
-- Documents 1000-5000 (30%): Use SUBSTRING @ $0 = No cost
-- Documents < 1000 (10%): Use original @ $0 = No cost
-- Average per document: $0.0000042 (vs. $0.000012 without filtering)
-- Savings: 65%
```

### 7. Warehouse Sizing Optimization

**Right-Size Your Warehouse:**

```sql
-- Monitor warehouse efficiency
SELECT
    warehouse_name,
    SUM(credits_used) as total_credits,
    COUNT(DISTINCT query_id) as query_count,
    ROUND(SUM(credits_used) / COUNT(DISTINCT query_id), 4) as credits_per_query,
    ROUND(SUM(execution_time) / 1000.0 / COUNT(DISTINCT query_id), 2) as avg_execution_seconds
FROM TABLE(information_schema.query_history())
WHERE start_time >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY warehouse_name
ORDER BY total_credits DESC;

-- Warehouse Cost Comparison (per second):
-- Small: $0.015 credits/sec → $54/hour
-- Medium: $0.030 credits/sec → $108/hour
-- Large: $0.060 credits/sec → $216/hour
-- X-Large: $0.120 credits/sec → $432/hour

-- Optimization example:
-- X-Large processing 10,000 rows in 5 minutes:
-- - Cost: 5 min × 60 sec/min × 0.120 credits/sec = $36
-- - Cost per row: $36 / 10,000 = $0.0036/row (Cortex cost: $0.000006)
-- Total cost: Cortex ($0.06) + Warehouse ($36) = $36.06

-- Solution: Use smaller warehouse for Cortex tasks
-- Medium warehouse: 5 min × 0.030 = $9
-- Total: Cortex ($0.06) + Warehouse ($9) = $9.06
-- Savings: 75% ($27)
```

---

## Monitoring and Budgeting

### Cost Tracking Dashboard

```sql
-- Create comprehensive cost tracking view
CREATE OR REPLACE VIEW cortex_ai_cost_dashboard AS
WITH daily_costs AS (
    SELECT
        DATE_TRUNC('day', start_time) as process_date,
        CASE
            WHEN query_text ILIKE '%SENTIMENT%' THEN 'Sentiment Analysis'
            WHEN query_text ILIKE '%CLASSIFY_TEXT%' THEN 'Text Classification'
            WHEN query_text ILIKE '%SUMMARIZE%' THEN 'Summarization'
            WHEN query_text ILIKE '%TRANSLATE%' THEN 'Translation'
            WHEN query_text ILIKE '%EXTRACT_ANSWER%' THEN 'Answer Extraction'
            ELSE 'Other'
        END as function_type,
        COUNT(DISTINCT query_id) as query_count,
        SUM(rows_produced) as rows_processed,
        -- Estimate Cortex costs based on function type
        ROUND(
            SUM(CASE
                WHEN query_text ILIKE '%SENTIMENT%' THEN rows_produced * 0.000006
                WHEN query_text ILIKE '%CLASSIFY_TEXT%' THEN rows_produced * 0.000006
                WHEN query_text ILIKE '%SUMMARIZE%' THEN rows_produced * 0.000012
                WHEN query_text ILIKE '%TRANSLATE%' THEN rows_produced * 0.000006
                WHEN query_text ILIKE '%EXTRACT_ANSWER%' THEN rows_produced * 0.000012
                ELSE 0
            END),
            2
        ) as estimated_cortex_cost_usd,
        ROUND(SUM(credits_used), 2) as warehouse_credits_used,
        ROUND(SUM(credits_used) * 4, 2) as warehouse_cost_usd
    FROM TABLE(information_schema.query_history())
    WHERE query_text ILIKE ANY ('%SENTIMENT%', '%CLASSIFY_TEXT%', '%SUMMARIZE%', '%TRANSLATE%', '%EXTRACT_ANSWER%')
    GROUP BY DATE_TRUNC('day', start_time), function_type
)
SELECT
    process_date,
    function_type,
    query_count,
    rows_processed,
    estimated_cortex_cost_usd,
    warehouse_cost_usd,
    estimated_cortex_cost_usd + warehouse_cost_usd as total_cost_usd,
    ROUND((estimated_cortex_cost_usd / (estimated_cortex_cost_usd + warehouse_cost_usd)) * 100, 1) as cortex_cost_percentage
FROM daily_costs
ORDER BY process_date DESC, function_type;
```

### Budget Alert System

```sql
-- Set monthly budget and track spending
CREATE OR REPLACE TABLE cortex_ai_budget (
    month_year CHAR(7),
    budget_usd DECIMAL(10, 2),
    PRIMARY KEY (month_year)
);

INSERT INTO cortex_ai_budget VALUES
('2024-01', 1000),
('2024-02', 1000),
('2024-03', 1500);

-- Create alert procedure
CREATE OR REPLACE PROCEDURE check_budget_status()
RETURNS TABLE (
    current_month CHAR(7),
    budget_usd DECIMAL(10, 2),
    actual_spent DECIMAL(10, 2),
    remaining_budget DECIMAL(10, 2),
    spent_percentage INT,
    status VARCHAR
)
LANGUAGE SQL
AS
$$
    WITH current_spending AS (
        SELECT
            TO_VARCHAR(CURRENT_DATE(), 'YYYY-MM') as month_year,
            ROUND(SUM(
                CASE
                    WHEN query_text ILIKE '%SENTIMENT%' THEN rows_produced * 0.000006
                    WHEN query_text ILIKE '%CLASSIFY_TEXT%' THEN rows_produced * 0.000006
                    WHEN query_text ILIKE '%SUMMARIZE%' THEN rows_produced * 0.000012
                    ELSE 0
                END
            ), 2) as total_cortex_cost
        FROM TABLE(information_schema.query_history())
        WHERE DATE_TRUNC('month', start_time) = DATE_TRUNC('month', CURRENT_DATE())
            AND query_text ILIKE ANY ('%SENTIMENT%', '%CLASSIFY_TEXT%', '%SUMMARIZE%', '%TRANSLATE%', '%EXTRACT_ANSWER%')
    )
    SELECT
        cs.month_year,
        cab.budget_usd,
        cs.total_cortex_cost as actual_spent,
        cab.budget_usd - cs.total_cortex_cost as remaining_budget,
        ROUND((cs.total_cortex_cost / cab.budget_usd) * 100, 1) as spent_percentage,
        CASE
            WHEN (cs.total_cortex_cost / cab.budget_usd) * 100 > 90 THEN 'CRITICAL'
            WHEN (cs.total_cortex_cost / cab.budget_usd) * 100 > 75 THEN 'WARNING'
            ELSE 'OK'
        END as status
    FROM current_spending cs
    JOIN cortex_ai_budget cab ON cs.month_year = cab.month_year;
$$;

-- Run budget check
CALL check_budget_status();
```

---

## Real-World Cost Scenarios

### Scenario 1: E-Commerce Platform

**Business Requirements:**
- 100 million products with customer reviews
- Real-time sentiment analysis for dashboard
- Monthly batch processing for historical analysis

**Cost Analysis:**

```sql
-- Real-time processing (daily new reviews)
-- 50,000 new reviews per day
-- Cost: 50,000 × 0.000006 = $0.30/day = $9/month

-- Monthly batch reprocessing
-- 100,000,000 reviews × 0.000006 = $600/month (one-time)

-- Optimization:
-- - Use sampling for exploratory analysis: -$300/month
-- - Implement caching for dashboard: -$200/month
-- - Schedule batch jobs off-peak: -$100/month (warehouse savings)
-- - Total monthly cost: $600 - $300 - $200 = $100 (Cortex) + warehouse

-- With optimization annual cost: ~$1,200-1,500
-- Without optimization: ~$5,000+
```

### Scenario 2: Customer Support Platform

**Business Requirements:**
- Classify 10,000 support tickets daily
- Summarize 1,000 complex issues weekly
- Extract answers from knowledge base

**Cost Analysis:**

```sql
-- Daily classification
-- 10,000 tickets × 0.000006 = $0.06/day = $1.80/month

-- Weekly summarization
-- 1,000 summaries × 0.000012 = $0.012/week = $0.05/month

-- Monthly answer extraction
-- 100,000 queries × 0.000012 = $1.20/month

-- Total base cost: ~$3.05/month

-- With optimization (sampling, caching, incremental):
-- Total monthly cost: ~$1.50/month
-- Annual savings: ~$18/month × 12 = $216
```

### Scenario 3: Enterprise NLP Pipeline

**Business Requirements:**
- Process 50 million documents monthly
- Multi-step pipeline: classification → summarization → sentiment
- Real-time and batch processing

**Cost Breakdown:**

```sql
-- Monthly processing volumes
-- Documents: 50,000,000
-- Classifications: 50,000,000 × $0.000006 = $300
-- Summarizations (30% of docs): 15,000,000 × $0.000012 = $180
-- Sentiment (100% of docs): 50,000,000 × $0.000006 = $300
-- Total Cortex cost: $780/month

-- Optimizations available
-- 1. Selective processing (60% reduction): -$468
-- 2. Caching (50% reduction on classification): -$150
-- 3. Sampling for new products (40% reduction): -$120
-- 4. Incremental updates (80% reduction): -$312

-- With all optimizations: $780 - $1,050 = Potential negative?
-- Realistic scenario: Apply 2-3 optimizations
-- Optimized cost: $780 - $630 = $150/month Cortex + warehouse

-- Annual cost comparison:
-- Without optimization: $9,360/year
-- With optimization: ~$2,000-3,000/year
-- Potential savings: 70%
```

---

## Cost Optimization Checklist

- [ ] Filter data before processing (minimum 30% reduction)
- [ ] Use sampling for development/testing (90% cost reduction)
- [ ] Implement caching with materialized views (50-80% reduction)
- [ ] Schedule batch jobs off-peak (10-30% warehouse savings)
- [ ] Process only new/changed data incrementally (50-90% reduction)
- [ ] Right-size warehouse for workload (20-50% reduction)
- [ ] Monitor costs weekly and set budget alerts
- [ ] Review and optimize queries monthly
- [ ] Document cost optimization rationale
- [ ] Train team on cost-efficient practices

---

## Tools and Resources

### Query Cost Analysis

```sql
-- Analyze cost of recent queries
SELECT
    query_id,
    query_text,
    rows_produced,
    ROUND(rows_produced * 0.000006, 4) as estimated_cost,
    execution_time / 1000.0 as execution_seconds,
    start_time
FROM TABLE(information_schema.query_history())
WHERE query_text ILIKE ANY ('%SENTIMENT%', '%CLASSIFY_TEXT%', '%SUMMARIZE%')
    AND start_time >= CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY execution_time DESC
LIMIT 20;
```

### Cost Calculator Template

Use this formula for accurate cost estimation:

```
Total Cost = (Sentiment Rows × $0.000006) +
             (Classification Rows × $0.000006) +
             (Summarization Rows × $0.000012) +
             (Translation Rows × $0.000006) +
             (Extract Answer Rows × $0.000012) +
             (Warehouse Credits × $4)
```

---

## Conclusion

Strategic cost optimization for Snowflake Cortex AI requires:

1. Understanding your cost drivers
2. Implementing selective processing
3. Leveraging caching and incremental updates
4. Monitoring spending actively
5. Regular optimization review

With proper optimization, organizations can reduce Cortex AI costs by 50-90% while maintaining functionality and performance.

---

**Document Version:** 1.0
**Last Updated:** January 2024
**Maintainer:** Ram Marapally
