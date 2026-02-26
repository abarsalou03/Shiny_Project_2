Project Title: GEDCOM Explorer + Relationship Tools (Shiny App)
Author: Alyson Barsalou
Platform: R Shiny (bslib + gt + DiagrammeR)


PROJECT OVERVIEW
-----------------

The GEDCOM Explorer + Relationship Tools App is an interactive Shiny
application designed to parse, explore, and visualize genealogical
data stored in GEDCOM (.ged) files. GEDCOM (Genealogical Data Communication) is a standardized plain text format used to exchange family tree data between genealogy software programs such as 23andMe, Ancestry, etc. This app reads GEDCOM files and transforms them into tidy data frames for analysis, visualization, and relationship exploration.

The application allows users to:

• Upload a GEDCOM file
• Search and filter individuals
• Explore ancestor subsets
• Visualize pedigree structures
• Compute shortest relationship paths
• Highlight connection paths in a graph

This app is designed for genealogical exploration, adoptee research
support, and educational purposes in bioinformatics and data science.


APP STRUCTURE
--------------

The app is organized into three main tabs:

1) GEDCOM Record Explorer
   - Upload and filter GEDCOM data
   - View individual records in a formatted gt table
   - Visualize pedigree/ancestor trees using DiagrammeR
   - Displays counts of filtered individuals and family subsets

2) Relationship Path Finder
   - Select two individuals
   - Compute the shortest connection path
   - View step-by-step relationship table
   - Visualize highlighted relationship graph
   - Uses Breadth-First Search (BFS) algorithm

3) DNA Segment Overlap Explorer
   - Placeholder for future development


CORE FEATURES
--------------

DATA PARSING
• Reads raw GEDCOM file using readLines()
• Extracts INDI (individual) and FAM (family) records
• Converts hierarchical GEDCOM structure into tidy tibbles

FILTERING
• Search by name 
• Filter by birth location
• Limit pedigree by:
    - Generations (1–8)
    - Branch (all / paternal / maternal)
    - Root individual

VISUALIZATION
• gt tables for clean tabular display
• DiagrammeR (Graphviz DOT) for:
    - Pedigree tree visualization
    - Relationship path highlighting
    

FILE STRUCTURE
---------------

ui.R
Defines:
• Page layout
• Inputs
• Outputs
• Tab navigation
• Cards and value boxes

server.R
Defines:
• Reactive data handling
• Filtering logic
• Pedigree subset logic
• BFS relationship path computation
• Render functions for tables and graphs

functions.R
Contains:
• GEDCOM parsing functions
• Family relationship utilities
• Ancestor traversal logic
• Graph-building utilities
• BFS path algorithm
• DOT string builders for DiagrammeR


REQUIRED R PACKAGES
--------------------

Install the following packages before running:

install.packages(c(
  "shiny",
  "bslib",
  "tidyverse",
  "stringr",
  "purrr",
  "tidyr",
  "DiagrammeR",
  "gt",
  "scales"
))



DATA REQUIREMENTS
------------------

• Upload a valid GEDCOM (.ged or .txt) file.
• Must contain properly structured INDI and FAM records.
• Missing relationship links may result in disconnected graphs.


LIMITATIONS
------------

• GEDCOM parsing supports common fields (NAME, SEX, BIRT, FAMC, FAMS, etc.)
• Complex GEDCOM tags may not be supported.
• Relationship path is based only on parent-child and spouse links.
• Large GEDCOM files may impact performance.


FUTURE DEVELOPMENT
-------------------

• DNA segment overlap visualization
• Improved styling and theming
• Exportable reports (PDF/HTML)
• Privacy filters for sensitive genealogical data
• Enhanced error handling for some GEDCOM files
