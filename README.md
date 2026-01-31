# Snowflake Cortex AI Examples

A comprehensive collection of production-ready examples for leveraging Snowflake Cortex AI features, including sentiment analysis, text classification, document summarization, and advanced NLP tasks.

**Author:** [Ram Marapally](https://github.com/rammarapally)

## Overview

Snowflake Cortex AI provides a suite of SQL-native functions for performing complex NLP and AI tasks directly within Snowflake, eliminating the need for external ML platforms or data movement. This repository contains working examples, best practices, and optimization strategies for production deployments.

## Key Features

- **SENTIMENT()** - Multi-language sentiment analysis with confidence scores
- **CLASSIFY_TEXT()** - Flexible text classification with custom categories
- **SUMMARIZE()** - Abstractive and extractive document summarization
- **TRANSLATE()** - Multi-language translation capabilities
- **EXTRACT_ANSWER()** - Question-answering from unstructured text

## Quick Start

### Prerequisites

- Snowflake account with Cortex AI access
- Appropriate warehouse and database permissions
- SQL knowledge and basic understanding of NLP concepts

### Setup

1. Clone this repository
2. Update connection parameters in your Snowflake client
3. Execute the setup scripts in the order provided
4. Review examples in the `examples/` directory

### First Example - Basic Sentiment Analysis

```sql
-- Create sample data
CREATE OR REPLACE TABLE sample_reviews (
    review_id INT,
    review_text VARCHAR,
    created_date DATE
);

INSERT INTO sample_reviews VALUES
(1, 'This product exceeded my expectations! Excellent quality.', '2024-01-15'),
(2, 'Terrible experience. Would not recommend to anyone.', '2024-01-16'),
(3, 'Average product, nothing special but does the job.', '2024-01-17');

-- Perform sentiment analysis
SELECT
    review_id,
    review_text,
    SENTIMENT(review_text) as sentiment_score,
    CASE
        WHEN SENTIMENT(review_text) > 0.5 THEN 'Positive'
        WHEN SENTIMENT(review_text) < -0.5 THEN 'Negative'
        ELSE 'Neutral'
    END as sentiment_label
FROM sample_reviews;
```

## Repository Structure

```
snowflake-cortex-ai-examples/
├── README.md (this file)
├── pipelines/
│   ├── sentiment/
│   │   └── sentiment_analysis_pipeline.sql
│   ├── classification/
│   │   └── text_classification_pipeline.sql
│   └── summarization/
│       └── document_summarization.sql
├── examples/
│   └── complete_nlp_pipeline.sql
├── docs/
│   ├── best-practices/
│   │   └── cortex-ai-best-practices.md
│   └── cost-optimization/
│       └── cortex-cost-guide.md
└── cheatsheets/
    └── cortex-functions-cheatsheet.md
```

## Cortex AI Functions Reference

### SENTIMENT(text_column)
Analyzes sentiment of text returning a score between -1.0 (negative) and 1.0 (positive).

**Use Cases:**
- Customer review analysis
- Social media monitoring
- Customer feedback processing
- Brand sentiment tracking

**Example:**
```sql
SELECT SENTIMENT(customer_feedback) FROM customer_feedback_table;
```

### CLASSIFY_TEXT(text_column, categories)
Classifies text into specified categories with confidence scores.

**Use Cases:**
- Email routing and categorization
- Support ticket classification
- Content moderation
- Intent recognition

**Example:**
```sql
SELECT CLASSIFY_TEXT(email_body, ['sales', 'support', 'billing']) FROM emails;
```

### SUMMARIZE(text_column)
Generates concise summaries from longer text documents.

**Use Cases:**
- Document summarization
- Meeting note condensing
- News article summarization
- Report generation

**Example:**
```sql
SELECT SUMMARIZE(document_content) FROM documents;
```

### TRANSLATE(text_column, from_language, to_language)
Translates text between supported languages.

**Supported Languages:** English, Spanish, French, German, Italian, Portuguese, Dutch, Russian, Chinese, Japanese, Korean, and more.

**Example:**
```sql
SELECT TRANSLATE(feedback, 'es', 'en') FROM spanish_feedback;
```

### EXTRACT_ANSWER(text_column, question)
Extracts answers to specific questions from text documents.

**Use Cases:**
- Information extraction from documents
- Question-answering systems
- Document intelligence
- Knowledge extraction

**Example:**
```sql
SELECT EXTRACT_ANSWER(document_text, 'What is the project timeline?') FROM documents;
```

## Cost Considerations

Snowflake Cortex AI is billed based on the number of rows processed:

- **SENTIMENT()**: Standard processing cost
- **CLASSIFY_TEXT()**: Standard processing cost
- **SUMMARIZE()**: Higher processing cost (more complex operation)
- **TRANSLATE()**: Standard processing cost
- **EXTRACT_ANSWER()**: Higher processing cost

### Cost Optimization Strategies

1. **Filter Before Processing** - Apply WHERE clauses to reduce rows processed
2. **Batch Processing** - Process data in batches during off-peak hours
3. **Caching Results** - Store results in materialized views
4. **Sampling** - For exploratory analysis, use SAMPLE() to reduce costs
5. **Incremental Updates** - Only process new/changed records

See `docs/cost-optimization/cortex-cost-guide.md` for detailed strategies.

## Best Practices

### Data Quality

- Ensure input text is properly cleaned (remove HTML, extra whitespace)
- Use consistent encoding (UTF-8 recommended)
- Handle NULL values explicitly
- Remove very short texts (< 10 characters) from sentiment analysis

### Performance

- Use appropriate warehouse sizing based on data volume
- Schedule heavy operations during off-peak hours
- Monitor query performance and execution time
- Implement incremental processing for large datasets

### Production Deployment

- Create staging tables for validation before updating production
- Implement error handling and retry logic
- Monitor costs and set up budget alerts
- Version control all SQL pipelines
- Implement data governance and compliance checks

See `docs/best-practices/cortex-ai-best-practices.md` for comprehensive guidance.

## Examples Included

### 1. Sentiment Analysis Pipeline
Complete pipeline for analyzing customer reviews, feedback, and social media sentiment with confidence scoring and trend analysis.

**File:** `pipelines/sentiment/sentiment_analysis_pipeline.sql`

### 2. Text Classification Pipeline
Multi-class text classification for categorizing support tickets, emails, and documents.

**File:** `pipelines/classification/text_classification_pipeline.sql`

### 3. Document Summarization
Batch document summarization with quality metrics and performance optimization.

**File:** `pipelines/summarization/document_summarization.sql`

### 4. Complete NLP Pipeline
End-to-end NLP pipeline combining multiple Cortex AI functions in a real-world scenario.

**File:** `examples/complete_nlp_pipeline.sql`

## Performance Tips

1. **Warehouse Configuration**
   - Use appropriate warehouse size for your data volume
   - Consider auto-scaling for variable workloads
   - Use larger warehouses for summarization tasks

2. **Query Optimization**
   - Partition data by date for incremental processing
   - Use clustering keys for frequently filtered columns
   - Implement materialized views for cached results

3. **Batch Processing**
   - Process data in manageable chunks (100K-1M rows per batch)
   - Implement checkpointing for fault tolerance
   - Use MERGE statements for idempotent updates

4. **Monitoring**
   - Track query execution time and credits consumed
   - Set up alerts for anomalous processing patterns
   - Monitor warehouse performance metrics

## Supported Languages

Cortex AI functions support processing in multiple languages:

- **SENTIMENT()**: English, Spanish, French, German, Italian, Portuguese
- **CLASSIFY_TEXT()**: Multilingual support
- **SUMMARIZE()**: English, Spanish, French, German
- **TRANSLATE()**: 50+ language pairs

## Troubleshooting

### Common Issues

**Issue:** "Cortex AI is not available in your region"
- **Solution:** Ensure your Snowflake account region supports Cortex AI

**Issue:** Function returns NULL for valid input
- **Solution:** Check input text encoding and remove special characters

**Issue:** High query execution time
- **Solution:** Reduce data volume using WHERE clauses, use sampling for testing

**Issue:** Unexpected classification results
- **Solution:** Ensure categories are distinct and representative

## Security and Compliance

- All processing happens within Snowflake
- Data never leaves your Snowflake account
- Comply with GDPR, CCPA, and other data privacy regulations
- Implement appropriate role-based access control (RBAC)
- Encrypt sensitive data at rest and in transit

## Advanced Topics

### Custom Category Definitions

Create meaningful categories for text classification that align with your business logic:

```sql
SELECT
    ticket_id,
    ticket_description,
    CLASSIFY_TEXT(
        ticket_description,
        ['billing_issue', 'technical_issue', 'feature_request', 'complaint']
    ) as ticket_category
FROM support_tickets;
```

### Multi-language Pipelines

Process content in multiple languages:

```sql
SELECT
    feedback_id,
    original_feedback,
    TRANSLATE(original_feedback, 'es', 'en') as translated_feedback,
    SENTIMENT(TRANSLATE(original_feedback, 'es', 'en')) as sentiment_score
FROM multilingual_feedback
WHERE language_code = 'es';
```

### Real-time vs Batch Processing

- **Batch Processing**: Use for historical data, large volumes, cost optimization
- **Real-time Processing**: Use for immediate analysis, API endpoints, streaming data

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Test all SQL examples in a development environment
2. Document use cases and performance characteristics
3. Include cost estimates for new examples
4. Update the main README with new features
5. Follow Snowflake SQL naming conventions

## Resources

- [Snowflake Cortex AI Documentation](https://docs.snowflake.com/en/user-guide/ml-functions)
- [Snowflake SQL Reference](https://docs.snowflake.com/en/sql-reference)
- [Snowflake Best Practices](https://docs.snowflake.com/en/guides-overview)
- [Cortex AI Function Reference](https://docs.snowflake.com/en/user-guide/ml-functions)

## License

This repository is provided as-is for educational and production use.

## Support

For issues, questions, or contributions:
1. Check the troubleshooting section above
2. Review the best practices guide
3. Consult the Snowflake documentation
4. Open an issue in the repository

## Version History

- **v1.0** - Initial release with core Cortex AI functions examples
- **v1.1** - Added cost optimization guide and performance tips
- **v1.2** - Enhanced examples with real-world use cases

---

**Last Updated:** January 2024
**Maintainer:** Ram Marapally
