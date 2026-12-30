CREATE SCHEMA identity;
CREATE SCHEMA preferences;
CREATE SCHEMA rooms;
CREATE SCHEMA devices;
CREATE SCHEMA telemetry;
CREATE SCHEMA decision;
CREATE SCHEMA alerts;
CREATE SCHEMA availability;

-- Supply UUID equality alongside range overlap in GiST indexes.
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;
