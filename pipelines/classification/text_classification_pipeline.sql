-- ============================================================================
-- Snowflake Cortex AI - Text Classification Pipeline
-- ============================================================================
-- Complete production-ready pipeline for multi-class text classification
-- Author: Ram Marapally (https://github.com/rammarapally)
-- ============================================================================

-- Setup: Create database and schema
CREATE DATABASE IF NOT EXISTS cortex_ai_demo;
CREATE SCHEMA IF NOT EXISTS cortex_ai_demo.text_classification;
USE DATABASE cortex_ai_demo;
USE SCHEMA text_classification;

-- ============================================================================
-- 1. CREATE CLASSIFICATION CATEGORIES TABLE
-- ============================================================================

CREATE OR REPLACE TABLE classification_categories (
    category_id INT PRIMARY KEY,
    category_name VARCHAR,
    category_description VARCHAR,
    created_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

-- Define classification categories for support tickets
INSERT INTO classification_categories (category_id, category_name, category_description)
VALUES
(1, 'billing_inquiry', 'Questions or issues related to billing, payments, and invoices'),
(2, 'technical_support', 'Technical issues, bugs, error messages, and system problems'),
(3, 'feature_request', 'Requests for new features or enhancements'),
(4, 'complaint', 'Complaints about product, service, or customer experience'),
(5, 'general_inquiry', 'General questions or inquiries about products and services'),
(6, 'account_management', 'Account creation, login, password, and account settings');

-- ============================================================================
-- 2. CREATE SOURCE DATA TABLE
-- ============================================================================

CREATE OR REPLACE TABLE support_tickets (
    ticket_id INT PRIMARY KEY,
    customer_id INT,
    ticket_title VARCHAR,
    ticket_description VARCHAR,
    priority VARCHAR,
    created_date TIMESTAMP,
    is_classified BOOLEAN DEFAULT FALSE,
    classified_date TIMESTAMP DEFAULT NULL
);

-- Insert sample support ticket data
INSERT INTO support_tickets (ticket_id, customer_id, ticket_title, ticket_description, priority, created_date)
VALUES
(1001, 201, 'Billing Issue', 'I was charged twice for my last order. Can you please refund the duplicate charge?', 'High', '2024-01-20 10:30:00'),
(1002, 202, 'Login Problem', 'I cannot log into my account. Keep getting an error saying invalid credentials even though I know my password is correct.', 'High', '2024-01-20 11:15:00'),
(1003, 203, 'Payment Method Update', 'I would like to update my credit card on file to a newer card.', 'Low', '2024-01-20 12:00:00'),
(1004, 204, 'Feature Request', 'Would love if you could add bulk export functionality to the dashboard. It would save us so much time.', 'Medium', '2024-01-20 13:45:00'),
(1005, 205, 'App Crash', 'The mobile app keeps crashing when I try to upload files. I have tried reinstalling but issue persists.', 'Critical', '2024-01-20 14:20:00'),
(1006, 206, 'Invoice Question', 'Can you explain the charges on invoice #INV-2024-001? Some items are unclear.', 'Medium', '2024-01-20 15:30:00'),
(1007, 207, 'Poor Service Experience', 'Disappointed with the customer service. Waited 2 hours on phone with no resolution. Very frustrated!', 'High', '2024-01-20 16:00:00'),
(1008, 208, 'Data Export Request', 'Can I export my data in CSV format? Need it for reporting purposes.', 'Low', '2024-01-20 17:15:00'),
(1009, 209, 'Subscription Cancel', 'Want to cancel my subscription but cannot find the option in settings. Need help with this.', 'Medium', '2024-01-20 18:00:00'),
(1010, 210, 'API Integration Help', 'Our developers need technical documentation for your API. We want to integrate your service into our platform.', 'Medium', '2024-01-20 19:30:00');

-- ============================================================================
-- 3. CREATE CLASSIFICATION RESULTS TABLE
-- ============================================================================

CREATE OR REPLACE TABLE classification_results (
    result_id INT AUTOINCREMENT,
    ticket_id INT,
    customer_id INT,
    ticket_title VARCHAR,
    ticket_description VARCHAR,
    primary_category VARCHAR,
    confidence_score FLOAT,
    secondary_category VARCHAR,
    secondary_confidence FLOAT,
    classification_reasoning VARCHAR,
    priority VARCHAR,
    assigned_team VARCHAR,
    classification_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (ticket_id) REFERENCES support_tickets(ticket_id)
);

-- ============================================================================
-- 4. CREATE TEAM ROUTING TABLE
-- ============================================================================

CREATE OR REPLACE TABLE team_routing (
    routing_id INT AUTOINCREMENT,
    ticket_id INT,
    primary_category VARCHAR,
    assigned_team VARCHAR,
    assigned_agent VARCHAR,
    ticket_priority VARCHAR,
    estimated_resolution_time VARCHAR,
    routed_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (ticket_id) REFERENCES support_tickets(ticket_id)
);

-- ============================================================================
-- 5. TEXT CLASSIFICATION PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE classify_tickets_batch(batch_size INT DEFAULT 100)
RETURNS TABLE (processed_count INT, distribution VARCHAR, avg_confidence FLOAT)
LANGUAGE SQL
AS
$$
DECLARE
    v_processed_count INT;
    v_distribution VARCHAR;
    v_avg_confidence FLOAT;
BEGIN
    -- Perform text classification on unclassified tickets
    INSERT INTO classification_results (
        ticket_id,
        customer_id,
        ticket_title,
        ticket_description,
        primary_category,
        confidence_score,
        secondary_category,
        secondary_confidence,
        classification_reasoning,
        priority,
        assigned_team
    )
    SELECT
        st.ticket_id,
        st.customer_id,
        st.ticket_title,
        st.ticket_description,
        CLASSIFY_TEXT(
            CONCAT(st.ticket_title, ' ', st.ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['category'] as primary_category,
        CLASSIFY_TEXT(
            CONCAT(st.ticket_title, ' ', st.ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['confidence'] as confidence_score,
        CLASSIFY_TEXT(
            CONCAT(st.ticket_title, ' ', st.ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['secondary_category'] as secondary_category,
        CLASSIFY_TEXT(
            CONCAT(st.ticket_title, ' ', st.ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['secondary_confidence'] as secondary_confidence,
        CASE
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['confidence'] >= 0.8
            THEN 'High confidence classification'
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['confidence'] >= 0.6
            THEN 'Medium confidence classification'
            ELSE 'Low confidence - manual review recommended'
        END as classification_reasoning,
        st.priority,
        CASE
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'billing_inquiry' THEN 'Billing Team'
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'technical_support' THEN 'Technical Support'
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'feature_request' THEN 'Product Team'
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'complaint' THEN 'Customer Success'
            WHEN CLASSIFY_TEXT(CONCAT(st.ticket_title, ' ', st.ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'account_management' THEN 'Account Management'
            ELSE 'General Support'
        END as assigned_team
    FROM support_tickets st
    WHERE st.is_classified = FALSE
    LIMIT batch_size;

    -- Insert routing information
    INSERT INTO team_routing (
        ticket_id,
        primary_category,
        assigned_team,
        ticket_priority,
        estimated_resolution_time
    )
    SELECT
        cr.ticket_id,
        cr.primary_category,
        cr.assigned_team,
        cr.priority,
        CASE
            WHEN cr.priority = 'Critical' THEN '1-2 hours'
            WHEN cr.priority = 'High' THEN '4-8 hours'
            WHEN cr.priority = 'Medium' THEN '1-2 days'
            ELSE '3-5 days'
        END as estimated_resolution_time
    FROM classification_results cr
    WHERE cr.classification_timestamp >= CURRENT_TIMESTAMP() - INTERVAL '1 minute';

    -- Update processed flag
    UPDATE support_tickets
    SET is_classified = TRUE,
        classified_date = CURRENT_TIMESTAMP()
    WHERE is_classified = FALSE AND ticket_id IN (
        SELECT ticket_id FROM classification_results
        WHERE classification_timestamp >= CURRENT_TIMESTAMP() - INTERVAL '1 minute'
    );

    -- Calculate statistics
    v_processed_count := (SELECT COUNT(*) FROM classification_results);
    v_distribution := (
        SELECT CONCAT(
            'Billing: ', COUNT(CASE WHEN primary_category = 'billing_inquiry' THEN 1 END), ', ',
            'Technical: ', COUNT(CASE WHEN primary_category = 'technical_support' THEN 1 END), ', ',
            'Features: ', COUNT(CASE WHEN primary_category = 'feature_request' THEN 1 END), ', ',
            'Complaints: ', COUNT(CASE WHEN primary_category = 'complaint' THEN 1 END), ', ',
            'General: ', COUNT(CASE WHEN primary_category = 'general_inquiry' THEN 1 END)
        )
        FROM classification_results
    );
    v_avg_confidence := (SELECT AVG(confidence_score) FROM classification_results);

    RETURN TABLE (SELECT v_processed_count, v_distribution, v_avg_confidence);
END
$$;

-- ============================================================================
-- 6. EXECUTE CLASSIFICATION PIPELINE
-- ============================================================================

CALL classify_tickets_batch(100);

-- ============================================================================
-- 7. VIEW CLASSIFICATION RESULTS
-- ============================================================================

-- Overall classification distribution
SELECT
    primary_category,
    COUNT(*) as ticket_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage,
    ROUND(AVG(confidence_score), 3) as avg_confidence,
    MIN(confidence_score) as min_confidence,
    MAX(confidence_score) as max_confidence
FROM classification_results
GROUP BY primary_category
ORDER BY ticket_count DESC;

-- Team workload distribution
SELECT
    assigned_team,
    COUNT(*) as assigned_tickets,
    COUNT(CASE WHEN ticket_priority = 'Critical' THEN 1 END) as critical_count,
    COUNT(CASE WHEN ticket_priority = 'High' THEN 1 END) as high_priority_count,
    ROUND(AVG(confidence_score), 3) as avg_classification_confidence
FROM classification_results
GROUP BY assigned_team
ORDER BY assigned_tickets DESC;

-- Detailed ticket classification view
SELECT
    ticket_id,
    ticket_title,
    SUBSTRING(ticket_description, 1, 60) as description_preview,
    primary_category,
    ROUND(confidence_score, 3) as confidence,
    secondary_category,
    assigned_team,
    ticket_priority,
    classification_timestamp
FROM classification_results
ORDER BY ticket_id;

-- ============================================================================
-- 8. CLASSIFICATION QUALITY METRICS
-- ============================================================================

-- High confidence classifications (>=0.8)
SELECT
    'High Confidence' as confidence_level,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM classification_results), 2) as percentage
FROM classification_results
WHERE confidence_score >= 0.8
UNION ALL
SELECT
    'Medium Confidence' as confidence_level,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM classification_results), 2) as percentage
FROM classification_results
WHERE confidence_score >= 0.6 AND confidence_score < 0.8
UNION ALL
SELECT
    'Low Confidence' as confidence_level,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM classification_results), 2) as percentage
FROM classification_results
WHERE confidence_score < 0.6
ORDER BY confidence_level DESC;

-- Secondary category analysis (multi-class detection)
SELECT
    primary_category,
    secondary_category,
    COUNT(*) as co_occurrence_count,
    ROUND(AVG(confidence_score), 3) as primary_confidence,
    ROUND(AVG(secondary_confidence), 3) as secondary_confidence
FROM classification_results
WHERE secondary_category IS NOT NULL
GROUP BY primary_category, secondary_category
ORDER BY co_occurrence_count DESC;

-- ============================================================================
-- 9. CREATE ROUTING AND ESCALATION RULES
-- ============================================================================

CREATE OR REPLACE PROCEDURE route_and_escalate()
RETURNS TABLE (escalated_count INT, routing_updated INT)
LANGUAGE SQL
AS
$$
DECLARE
    v_escalated_count INT;
    v_routing_updated INT;
BEGIN
    -- Escalate critical complaints to management
    UPDATE team_routing
    SET assigned_team = 'Management Review'
    WHERE ticket_priority = 'Critical'
        AND ticket_id IN (
            SELECT ticket_id FROM classification_results
            WHERE primary_category = 'complaint'
        );

    v_escalated_count := (SELECT ROW_COUNT());

    -- Route high-priority technical issues to senior engineers
    UPDATE team_routing
    SET assigned_team = 'Senior Technical Support'
    WHERE ticket_priority IN ('Critical', 'High')
        AND ticket_id IN (
            SELECT ticket_id FROM classification_results
            WHERE primary_category = 'technical_support'
        );

    v_routing_updated := (SELECT ROW_COUNT());

    RETURN TABLE (SELECT v_escalated_count, v_routing_updated);
END
$$;

-- Execute routing procedure
CALL route_and_escalate();

-- ============================================================================
-- 10. CREATE MATERIALIZED VIEW FOR DASHBOARDS
-- ============================================================================

CREATE OR REPLACE VIEW ticket_routing_dashboard AS
SELECT
    cr.ticket_id,
    cr.ticket_title,
    cr.primary_category,
    cr.assigned_team,
    cr.ticket_priority,
    ROUND(cr.confidence_score, 3) as classification_confidence,
    tr.estimated_resolution_time,
    cr.classification_timestamp,
    DATEDIFF('hour', cr.classification_timestamp, CURRENT_TIMESTAMP()) as hours_in_queue,
    CASE
        WHEN cr.ticket_priority = 'Critical' AND DATEDIFF('hour', cr.classification_timestamp, CURRENT_TIMESTAMP()) > 1 THEN 'Overdue'
        WHEN cr.ticket_priority = 'High' AND DATEDIFF('hour', cr.classification_timestamp, CURRENT_TIMESTAMP()) > 4 THEN 'Overdue'
        WHEN cr.ticket_priority = 'Medium' AND DATEDIFF('day', cr.classification_timestamp, CURRENT_DATE()) > 1 THEN 'Overdue'
        ELSE 'On Time'
    END as sla_status
FROM classification_results cr
LEFT JOIN team_routing tr ON cr.ticket_id = tr.ticket_id;

-- ============================================================================
-- 11. SINGLE TICKET REAL-TIME CLASSIFICATION
-- ============================================================================

CREATE OR REPLACE PROCEDURE classify_single_ticket(
    p_ticket_title VARCHAR,
    p_ticket_description VARCHAR,
    p_priority VARCHAR
)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'primary_category', CLASSIFY_TEXT(
            CONCAT(p_ticket_title, ' ', p_ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['category'],
        'confidence_score', CLASSIFY_TEXT(
            CONCAT(p_ticket_title, ' ', p_ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['confidence'],
        'secondary_category', CLASSIFY_TEXT(
            CONCAT(p_ticket_title, ' ', p_ticket_description),
            ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management']
        )['secondary_category'],
        'recommended_team', CASE
            WHEN CLASSIFY_TEXT(CONCAT(p_ticket_title, ' ', p_ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'billing_inquiry' THEN 'Billing Team'
            WHEN CLASSIFY_TEXT(CONCAT(p_ticket_title, ' ', p_ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'technical_support' THEN 'Technical Support'
            WHEN CLASSIFY_TEXT(CONCAT(p_ticket_title, ' ', p_ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'feature_request' THEN 'Product Team'
            WHEN CLASSIFY_TEXT(CONCAT(p_ticket_title, ' ', p_ticket_description), ['billing_inquiry', 'technical_support', 'feature_request', 'complaint', 'general_inquiry', 'account_management'])['category'] = 'complaint' THEN 'Customer Success'
            ELSE 'General Support'
        END,
        'priority', p_priority,
        'classification_timestamp', CURRENT_TIMESTAMP()
    ) as result;
$$;

-- Use the real-time classification procedure
CALL classify_single_ticket(
    'Cannot Access Account',
    'I am unable to log into my account and need immediate assistance.',
    'High'
);

-- ============================================================================
-- 12. CUSTOM CLASSIFICATION EXAMPLES
-- ============================================================================

-- Example 1: Email classification
SELECT
    CLASSIFY_TEXT(
        'Hello, I would like to purchase your product. Can you send me a quote?',
        ['sales_inquiry', 'support_request', 'complaint', 'general_inquiry']
    ) as email_classification;

-- Example 2: Content moderation
SELECT
    CLASSIFY_TEXT(
        'This product is amazing and I love it!',
        ['appropriate', 'spam', 'inappropriate', 'suspicious']
    ) as content_moderation;

-- Example 3: Intent classification for chatbots
SELECT
    CLASSIFY_TEXT(
        'I want to reset my password',
        ['account_reset', 'billing_inquiry', 'general_help', 'complaint']
    ) as user_intent;

-- ============================================================================
-- 13. COST AND PERFORMANCE OPTIMIZATION
-- ============================================================================

-- Query execution monitoring
SELECT
    query_id,
    query_text,
    execution_time,
    ROUND(compilation_time / 1000.0, 2) as compilation_seconds,
    ROUND(execution_time / 1000.0, 2) as execution_seconds,
    rows_produced,
    credited_execution_time
FROM TABLE(information_schema.query_history())
WHERE query_text ILIKE '%CLASSIFY_TEXT%'
ORDER BY execution_time DESC
LIMIT 10;

-- Cost estimation for classification operations
SELECT
    'Text Classification' as operation,
    COUNT(*) as records_processed,
    ROUND(COUNT(*) * 0.000003, 6) as estimated_credits,
    CURRENT_TIMESTAMP() as calculation_time
FROM classification_results;

-- ============================================================================
-- PERFORMANCE TIPS
-- ============================================================================
-- 1. Indexing strategy:
--    CREATE INDEX idx_priority ON support_tickets(priority);
--    CREATE INDEX idx_created_date ON support_tickets(created_date);
--
-- 2. Clustering recommendation:
--    ALTER TABLE support_tickets CLUSTER BY (assigned_team, priority);
--
-- 3. Batch size optimization:
--    - Test with 100, 500, 1000 rows
--    - Monitor warehouse CPU and memory
--    - Use X-Large warehouse for > 100K rows
--
-- 4. Incremental processing:
--    - Use WHERE is_classified = FALSE
--    - Schedule during off-peak hours
--    - Monitor SLA metrics continuously

-- ============================================================================
