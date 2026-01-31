# Snowflake Cortex AI - Functions Quick Reference Cheatsheet

**Author:** Ram Marapally (https://github.com/rammarapally)

A quick reference guide for all Snowflake Cortex AI functions with syntax, examples, and common use cases.

---

## Table of Contents

1. [SENTIMENT()](#sentiment)
2. [CLASSIFY_TEXT()](#classify_text)
3. [SUMMARIZE()](#summarize)
4. [TRANSLATE()](#translate)
5. [EXTRACT_ANSWER()](#extract_answer)
6. [Quick Comparison](#quick-comparison)
7. [Common Patterns](#common-patterns)

---

## SENTIMENT()

### Syntax

```sql
SENTIMENT(text_column [, language])
```

### Returns

Float between -1.0 (very negative) and 1.0 (very positive)

### Parameters

| Parameter | Type | Required | Notes |
|---|---|---|---|
| text_column | VARCHAR | Yes | Text to analyze |
| language | VARCHAR | No | Defaults to English detection |

### Basic Example

```sql
SELECT
    review_id,
    review_text,
    SENTIMENT(review_text) as sentiment_score
FROM customer_reviews
LIMIT 5;
```

### Output
```
review_id | review_text                    | sentiment_score
----------|-------------------------------|----------------
1         | Excellent product!            | 0.95
2         | Terrible quality               | -0.85
3         | It's okay, nothing special     | -0.05
```

### Classification Example

```sql
SELECT
    review_id,
    review_text,
    SENTIMENT(review_text) as raw_score,
    CASE
        WHEN SENTIMENT(review_text) > 0.5 THEN 'Positive'
        WHEN SENTIMENT(review_text) < -0.5 THEN 'Negative'
        ELSE 'Neutral'
    END as sentiment_label
FROM customer_reviews;
```

### Confidence Level Example

```sql
SELECT
    review_id,
    review_text,
    SENTIMENT(review_text) as sentiment_score,
    CASE
        WHEN ABS(SENTIMENT(review_text)) >= 0.7 THEN 'High'
        WHEN ABS(SENTIMENT(review_text)) >= 0.4 THEN 'Medium'
        ELSE 'Low'
    END as confidence_level
FROM customer_reviews;
```

### Aggregate Example

```sql
SELECT
    product_id,
    COUNT(*) as review_count,
    ROUND(AVG(SENTIMENT(review_text)), 3) as avg_sentiment,
    COUNT(CASE WHEN SENTIMENT(review_text) > 0.5 THEN 1 END) as positive_count,
    COUNT(CASE WHEN SENTIMENT(review_text) < -0.5 THEN 1 END) as negative_count
FROM customer_reviews
GROUP BY product_id
ORDER BY avg_sentiment DESC;
```

### Performance

- **Cost**: $0.000006 per row
- **Speed**: ~10K-100K rows/minute on Large warehouse
- **Supported Languages**: 20+ (auto-detected)

### Common Use Cases

- Customer review analysis
- Social media sentiment tracking
- Brand monitoring
- Product feedback analysis
- Market research

---

## CLASSIFY_TEXT()

### Syntax

```sql
CLASSIFY_TEXT(text_column, array_of_categories)
```

### Returns

Object with:
- `category` (VARCHAR) - Primary classification
- `confidence` (FLOAT) - Confidence score 0-1
- `secondary_category` (VARCHAR) - Secondary match
- `secondary_confidence` (FLOAT) - Secondary confidence

### Parameters

| Parameter | Type | Required | Notes |
|---|---|---|---|
| text_column | VARCHAR | Yes | Text to classify |
| categories | ARRAY | Yes | Array of category strings |

### Basic Example

```sql
SELECT
    ticket_id,
    ticket_description,
    CLASSIFY_TEXT(ticket_description,
        ['billing', 'technical_support', 'feature_request', 'complaint']
    ) as classification_result
FROM support_tickets
LIMIT 5;
```

### Output
```
ticket_id | ticket_description        | classification_result
-----------|---------------------------|----------------------------------
101        | I was charged twice       | {"category":"billing","confidence":0.92,...}
102        | App keeps crashing        | {"category":"technical_support","confidence":0.88,...}
```

### Extract Classification Components

```sql
SELECT
    ticket_id,
    ticket_description,
    CLASSIFY_TEXT(ticket_description,
        ['billing', 'technical_support', 'feature_request', 'complaint']
    )['category'] as primary_category,
    CLASSIFY_TEXT(ticket_description,
        ['billing', 'technical_support', 'feature_request', 'complaint']
    )['confidence'] as confidence_score,
    CLASSIFY_TEXT(ticket_description,
        ['billing', 'technical_support', 'feature_request', 'complaint']
    )['secondary_category'] as secondary_category
FROM support_tickets;
```

### Confidence Filtering Example

```sql
SELECT
    ticket_id,
    CLASSIFY_TEXT(description, ['billing', 'technical', 'support', 'other'])['category'] as category
FROM support_tickets
WHERE CLASSIFY_TEXT(description, ['billing', 'technical', 'support', 'other'])['confidence'] >= 0.7;
```

### Multi-Level Classification

```sql
SELECT
    document_id,
    -- First level: document type
    CLASSIFY_TEXT(content, ['report', 'email', 'manual', 'contract'])['category'] as doc_type,
    -- Second level: subject matter (based on content)
    CLASSIFY_TEXT(content, ['financial', 'technical', 'legal', 'operational'])['category'] as subject_matter
FROM documents;
```

### Performance

- **Cost**: $0.000006 per row
- **Speed**: ~10K-100K rows/minute on Large warehouse
- **Categories**: Up to 50+ recommended

### Common Use Cases

- Email routing
- Support ticket categorization
- Content moderation
- Document type classification
- Intent recognition

---

## SUMMARIZE()

### Syntax

```sql
SUMMARIZE(text_column [, length_hint])
```

### Returns

VARCHAR - Summary of the input text

### Parameters

| Parameter | Type | Required | Notes |
|---|---|---|---|
| text_column | VARCHAR | Yes | Text to summarize |
| length_hint | INTEGER | No | Approximate target length |

### Basic Example

```sql
SELECT
    article_id,
    article_title,
    SUMMARIZE(article_content) as summary
FROM articles
WHERE LENGTH(article_content) > 1000
LIMIT 5;
```

### Output
```
article_id | article_title              | summary
-----------|--------------------------|------------------------------------------------------
1          | Market Analysis Q4 2024  | This report discusses Q4 market trends including...
2          | Product Launch News      | New product launched successfully with strong...
```

### Compression Analysis Example

```sql
SELECT
    document_id,
    document_title,
    LENGTH(document_content) as original_length,
    LENGTH(SUMMARIZE(document_content)) as summary_length,
    ROUND(
        (1.0 - (LENGTH(SUMMARIZE(document_content)) /
         NULLIF(LENGTH(document_content), 0))) * 100,
        2
    ) as compression_percentage
FROM documents
ORDER BY compression_percentage DESC;
```

### Quality Assessment Example

```sql
SELECT
    document_id,
    document_title,
    CASE
        WHEN LENGTH(SUMMARIZE(content)) / NULLIF(LENGTH(content), 0) < 0.25 THEN 'Excellent Compression'
        WHEN LENGTH(SUMMARIZE(content)) / NULLIF(LENGTH(content), 0) < 0.4 THEN 'Good Compression'
        WHEN LENGTH(SUMMARIZE(content)) / NULLIF(LENGTH(content), 0) < 0.5 THEN 'Fair Compression'
        ELSE 'Poor Compression'
    END as quality_rating,
    SUMMARIZE(content) as generated_summary
FROM documents
WHERE LENGTH(content) > 500;
```

### Batch Summarization with Logging

```sql
CREATE OR REPLACE TABLE summary_log AS
SELECT
    document_id,
    original_word_count,
    summary_word_count,
    compression_ratio,
    SUMMARIZE(content) as summary
FROM (
    SELECT
        document_id,
        LENGTH(content) / 5 as original_word_count,
        LENGTH(SUMMARIZE(content)) / 5 as summary_word_count,
        ROUND((1.0 - (LENGTH(SUMMARIZE(content)) / NULLIF(LENGTH(content), 0))) * 100, 2) as compression_ratio,
        content
    FROM large_documents
);
```

### Performance

- **Cost**: $0.000012 per row (2x more expensive)
- **Speed**: ~1K-10K rows/minute on Large warehouse
- **Min Length**: 100 characters recommended

### Common Use Cases

- Meeting note summarization
- Document digests
- News article summarization
- Long-form content condensing
- Report generation

---

## TRANSLATE()

### Syntax

```sql
TRANSLATE(text_column, source_language, target_language)
```

### Returns

VARCHAR - Translated text

### Parameters

| Parameter | Type | Required | Notes |
|---|---|---|---|
| text_column | VARCHAR | Yes | Text to translate |
| source_language | VARCHAR | Yes | Source language code (e.g., 'es', 'fr') |
| target_language | VARCHAR | Yes | Target language code (e.g., 'en') |

### Supported Languages

```
English: en
Spanish: es
French: fr
German: de
Italian: it
Portuguese: pt
Dutch: nl
Russian: ru
Chinese: zh
Japanese: ja
Korean: ko
Hindi: hi
Arabic: ar
Polish: pl
Swedish: sv
```

### Basic Example

```sql
SELECT
    feedback_id,
    original_language,
    feedback_text,
    TRANSLATE(feedback_text, 'es', 'en') as translated_text
FROM customer_feedback
WHERE original_language = 'es'
LIMIT 5;
```

### Output
```
feedback_id | original_language | feedback_text          | translated_text
------------|------------------|------------------------|------------------------
1           | es               | Producto excelente     | Excellent product
2           | es               | Servicio muy malo      | Very bad service
```

### Multi-Language Pipeline

```sql
SELECT
    feedback_id,
    original_language,
    feedback_text,
    TRANSLATE(feedback_text, original_language, 'en') as english_text,
    SENTIMENT(TRANSLATE(feedback_text, original_language, 'en')) as sentiment_score
FROM multilingual_feedback
WHERE original_language != 'en';
```

### Language Detection and Translation

```sql
SELECT
    feedback_id,
    feedback_text,
    -- Translate from Spanish to English
    TRANSLATE(feedback_text, 'es', 'en') as translated_en,
    -- Translate from Spanish to French
    TRANSLATE(feedback_text, 'es', 'fr') as translated_fr,
    -- Translate from Spanish to German
    TRANSLATE(feedback_text, 'es', 'de') as translated_de
FROM spanish_feedback;
```

### Round-Trip Translation Check

```sql
-- Verify translation quality
SELECT
    feedback_id,
    original_spanish,
    TRANSLATE(original_spanish, 'es', 'en') as to_english,
    TRANSLATE(TRANSLATE(original_spanish, 'es', 'en'), 'en', 'es') as back_to_spanish,
    original_spanish = TRANSLATE(TRANSLATE(original_spanish, 'es', 'en'), 'en', 'es') as round_trip_match
FROM spanish_feedback
LIMIT 10;
```

### Performance

- **Cost**: $0.000006 per row
- **Speed**: ~10K-100K rows/minute on Large warehouse
- **Language Support**: 50+ language pairs

### Common Use Cases

- Customer support for multilingual users
- Internationalization (i18n)
- Global content analysis
- Multilingual NLP pipelines
- Data integration from multiple sources

---

## EXTRACT_ANSWER()

### Syntax

```sql
EXTRACT_ANSWER(text_column, question)
```

### Returns

VARCHAR - Answer extracted from the text

### Parameters

| Parameter | Type | Required | Notes |
|---|---|---|---|
| text_column | VARCHAR | Yes | Text/document to search |
| question | VARCHAR | Yes | Question to answer |

### Basic Example

```sql
SELECT
    document_id,
    document_content,
    EXTRACT_ANSWER(
        document_content,
        'What is the project timeline?'
    ) as project_timeline,
    EXTRACT_ANSWER(
        document_content,
        'Who is the project manager?'
    ) as project_manager
FROM project_documents
LIMIT 5;
```

### Output
```
document_id | document_content        | project_timeline  | project_manager
------------|-------------------------|-------------------|------------------------
1           | Project starts Jan...   | January to March  | John Smith
2           | Timeline is Q2...       | Q2 2024          | Sarah Johnson
```

### Knowledge Base Search

```sql
SELECT
    article_id,
    article_title,
    EXTRACT_ANSWER(
        article_content,
        'How do I reset my password?'
    ) as answer_to_reset_password
FROM knowledge_base_articles
WHERE EXTRACT_ANSWER(article_content, 'How do I reset my password?') IS NOT NULL
LIMIT 10;
```

### Customer Issue Resolution

```sql
SELECT
    ticket_id,
    customer_question,
    ticket_description,
    EXTRACT_ANSWER(
        ticket_description,
        customer_question
    ) as extracted_answer,
    EXTRACT_ANSWER(
        ticket_description,
        'What was the error message?'
    ) as error_message,
    EXTRACT_ANSWER(
        ticket_description,
        'What operating system is being used?'
    ) as operating_system
FROM support_tickets;
```

### Information Extraction from Contracts

```sql
SELECT
    contract_id,
    contract_text,
    EXTRACT_ANSWER(contract_text, 'What is the contract duration?') as duration,
    EXTRACT_ANSWER(contract_text, 'What is the payment amount?') as payment,
    EXTRACT_ANSWER(contract_text, 'Who are the parties involved?') as parties,
    EXTRACT_ANSWER(contract_text, 'What are the termination conditions?') as termination_conditions
FROM contracts;
```

### Document Intelligence Pipeline

```sql
SELECT
    document_id,
    document_type,
    EXTRACT_ANSWER(content, 'What is the main objective?') as objective,
    EXTRACT_ANSWER(content, 'What are the key risks?') as key_risks,
    EXTRACT_ANSWER(content, 'What is the budget?') as budget,
    EXTRACT_ANSWER(content, 'Who approved this document?') as approver,
    EXTRACT_ANSWER(content, 'What is the effective date?') as effective_date
FROM documents;
```

### Performance

- **Cost**: $0.000012 per row (2x more expensive)
- **Speed**: ~1K-10K rows/minute on Large warehouse
- **Accuracy**: Higher with specific, well-defined questions

### Common Use Cases

- FAQ automation
- Contract analysis
- Resume screening
- Document intelligence
- Information extraction
- Knowledge base search

---

## Quick Comparison

### Function Comparison Table

| Feature | SENTIMENT | CLASSIFY_TEXT | SUMMARIZE | TRANSLATE | EXTRACT_ANSWER |
|---------|-----------|---------------|-----------|-----------|----------------|
| **Cost** | $0.000006 | $0.000006 | $0.000012 | $0.000006 | $0.000012 |
| **Speed** | Very Fast | Very Fast | Moderate | Very Fast | Moderate |
| **Complexity** | Low | Low | High | Moderate | High |
| **Use Case** | Sentiment | Classification | Summary | Translation | Extraction |
| **Output Type** | Float | Object | Text | Text | Text |
| **Min Text Length** | 5 chars | 10 chars | 100 chars | 5 chars | 50 chars |
| **Language Support** | 20+ | Multilingual | English+ | 50+ pairs | Multilingual |

### Cost Comparison

```sql
-- Process 1 million records
Operation                   Cost
SENTIMENT (1M rows)         $6.00
CLASSIFY_TEXT (1M rows)     $6.00
SUMMARIZE (1M rows)        $12.00
TRANSLATE (1M rows)         $6.00
EXTRACT_ANSWER (1M rows)   $12.00
```

### Processing Speed

```
Benchmark on Large Warehouse (1M rows):

SENTIMENT:       ~100-200 seconds ($0-1)
CLASSIFY_TEXT:   ~100-200 seconds ($0-1)
SUMMARIZE:       ~300-600 seconds ($1-2)
TRANSLATE:       ~100-200 seconds ($0-1)
EXTRACT_ANSWER:  ~300-600 seconds ($1-2)
```

---

## Common Patterns

### Pattern 1: Multi-Function Pipeline

```sql
SELECT
    ticket_id,
    ticket_description,
    -- Classification
    CLASSIFY_TEXT(ticket_description, ['billing', 'support', 'feature'])['category'] as category,
    -- Sentiment
    SENTIMENT(ticket_description) as sentiment,
    -- Answer extraction
    EXTRACT_ANSWER(ticket_description, 'What is the main issue?') as main_issue,
    -- Summary (if long)
    CASE
        WHEN LENGTH(ticket_description) > 500
        THEN SUMMARIZE(ticket_description)
        ELSE ticket_description
    END as issue_summary
FROM support_tickets;
```

### Pattern 2: Error Handling

```sql
SELECT
    id,
    text,
    CASE
        WHEN text IS NULL THEN 'NULL'
        WHEN LENGTH(TRIM(text)) = 0 THEN 'EMPTY'
        WHEN LENGTH(TRIM(text)) < 10 THEN 'TOO_SHORT'
        ELSE SENTIMENT(text)
    END as sentiment_score
FROM feedback;
```

### Pattern 3: Batch Processing with Tracking

```sql
CREATE OR REPLACE PROCEDURE batch_process_cortex()
RETURNS TABLE (processed INT, cost FLOAT)
LANGUAGE SQL
AS
$$
    INSERT INTO cortex_results
    SELECT
        id,
        SENTIMENT(text) as sentiment,
        CLASSIFY_TEXT(text, ['cat1', 'cat2'])['category'] as category
    FROM raw_data
    WHERE processed = FALSE;

    RETURN TABLE (
        SELECT
            ROW_COUNT(),
            ROW_COUNT() * 0.000012
    );
$$;
```

### Pattern 4: Conditional Processing

```sql
SELECT
    id,
    content,
    -- Use different functions based on content length
    CASE
        WHEN LENGTH(content) < 100 THEN SENTIMENT(content)
        WHEN LENGTH(content) < 500 THEN SENTIMENT(SUMMARIZE(content))
        ELSE SENTIMENT(SUBSTRING(content, 1, 500))
    END as sentiment_score
FROM documents;
```

### Pattern 5: Caching Results

```sql
-- First run: compute and cache
CREATE MATERIALIZED VIEW cortex_cache AS
SELECT
    id,
    SENTIMENT(text) as sentiment,
    CLASSIFY_TEXT(text, ['a', 'b', 'c'])['category'] as category
FROM source_data;

-- Subsequent queries: use cache
SELECT * FROM cortex_cache WHERE category = 'a';

-- Refresh periodically
ALTER MATERIALIZED VIEW cortex_cache REFRESH;
```

### Pattern 6: Language Detection

```sql
-- Auto-detect language and translate if needed
SELECT
    id,
    content,
    CASE
        WHEN original_language != 'en'
        THEN TRANSLATE(content, original_language, 'en')
        ELSE content
    END as english_content,
    SENTIMENT(
        CASE
            WHEN original_language != 'en'
            THEN TRANSLATE(content, original_language, 'en')
            ELSE content
        END
    ) as sentiment
FROM multilingual_content;
```

---

## Performance Tips

1. **Filter First**: Reduce data before Cortex AI functions
2. **Batch Similar Operations**: Group by function type
3. **Schedule Off-Peak**: Use TASK for batch processing
4. **Sample for Testing**: Use SAMPLE() for development
5. **Cache Results**: Use materialized views for repeated analysis
6. **Monitor Costs**: Track credit consumption regularly

## Common Mistakes to Avoid

- ❌ Processing NULL values → ✓ Filter with IS NOT NULL
- ❌ Very short text → ✓ Enforce minimum length requirements
- ❌ Processing without language detection → ✓ Handle multilingual data
- ❌ Recalculating same results → ✓ Use caching and materialized views
- ❌ Ignoring cost implications → ✓ Monitor and optimize spending

---

**Last Updated:** January 2024
**Maintainer:** Ram Marapally
