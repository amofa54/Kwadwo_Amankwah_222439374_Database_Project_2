-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Hospital Management and Patient Record System
-- Script 01: Create the database
--
-- Run while connected to the default "postgres" database.
-- pgAdmin: run this ONE statement on its own (highlight it, press F5).
-- If hospital_db already exists and you want to start again, first run
-- this line on its own:   DROP DATABASE IF EXISTS hospital_db;
-- =====================================================================

CREATE DATABASE hospital_db
    WITH ENCODING = 'UTF8';
