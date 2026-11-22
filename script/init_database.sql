/*
This SQL script initializes the data warehouse by performing the following steps:
*/
-- 1. Drop the existing database if it exists and create a new one
DROP DATABASE IF EXISTS datawarehouse;
CREATE DATABASE datawarehouse;

-- 2. connect ke database datawarehouse
\c datawarehouse;

-- 3. Create the necessary schemas for the data warehouse
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

