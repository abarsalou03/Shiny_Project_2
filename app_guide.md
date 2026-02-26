# Quick Reference

This serves as a quick reference for the Shiny App. It is a collection of bulleted lists to inform the user of important components, variable names, and reactive values, as well as how they interact.

[Shiny Gallery for Quick Reference](https://shiny.posit.co/r/gallery/)

### Layout description
Describe the layout or post a link/image of the intended html layout for your app.

### Inputs
The bullets below take the general form:

> shiny Component  |  **variable_name** | optional: args

GEDCOM Record Explorer (Tab 1)
> fileInout  |  **gedcom_file** | accept = c(".ged", ."txt")
> textInput  |  **name_search** | default value = ""
> selectInput  |  **loc_filter** | choice initially = "All" but updates after file loads 
> sliderInput  |  **gen_filter** | min=1, max=8, value=4, step=1
> radioButtons  |  **branch_filter** | choices = c("all","paternal","maternal"), selected="all"
> selectInput  |  **root_id** | choices = character(0) (updated after file load)

Relationship Path Finder (Tab 2)
> selectInput  |  **path_a** | choices = character(0) (updated after file load)
> selectInput  |  **path_b** | choices = character(0) (updated after file load)
> actionButton  |  **compute_path** | class = "btn-primary"


### Outputs
The bullets below take the general form:

> Shiny Component  |  **variable_name**  | (inputs required)  | optional: function used

Value Boxes (Tab 1)
> textOutput  |  **count_individuals**  | (name_search, loc_filter, gedcom_file)  | renderText()
> textOutput  |  **count_families**  | (root_id, gen_filter, branch_filter, gedcom_file)  | renderText()

Table + Pedigree (Tab 1)
> gt_output  |  **indi_table**  | (name_search, loc_filter, gedcom_file) | gt::render_gt() + gt()  
> gtVizOutput  |  **pedigree_graph**  | (root_id, gen_filter, branch_filter, gedcom_file)  | DiagrammeR::renderGrViz() + build_dot_pedigree()

Relationship Results (Tab 2)
> gt_output  |  **path_table**  | (compute_path click, path_a, path_b, gedcom_file) | gt::render_gt() + bfs_path()
> uiOutput  |  **path_message**  | compute_path click, path_a, path_b, gedcom_file) | renderUI()
> grVizOutput  |  **path_graph**  | (compute_path click, path_a, path_b, gedcom_file) | DiagrammeR::renderGrViz() + build_dot_path()

### Reactive components and Server

> component type | **variable_name(s)** | Events that trigger 

> reactive | **ged_data** | updates when gedcom_file changes (upload/replace)
> reactive | **individuals** | updates when ged_data() changes
> reactive | **families** | updates when ged_data() changes
> oberveEvent | **(dropdown updates)** | triggers when individuals() changes
> reactive | **filtered_individuals** | triggers on changes to: individuals(), name_search, loc_filter
> reactive | **pedigree_subset** | triggers on changes to: individuals(), families(), root_id, gen_filter, branch_filter
> eventReactive | **path_result** | triggers only when compute_path is clicked


### Functions and Set up

> **function_name**  |  (inputs)  | purpose

GEDCOM Parsing 
> **read_gedcom_tidy**  |  (path)  | Reads GEDCOM lines and returns a list: individuals tibble + families tibble
> **safe_extract_ids**  |  (lines, pattern)  | Extracts GEDCOM IDs safely (returns character vector)
> **split_ids**  |  (x)  | Splits comma-separated GEDCOM ID strings into a vector
> **first_or_na**  |  (x)  | Returns first element or NA safely
> **get_year**  |  (date_raw)  | Extracts a 4-digit year from GEDCOM date strings
> **%||%**  |  (a,b)  | Uses b if a is NULL/empty)

Family relationships
> **get_parents**  |  (ind_id, individuals, families)  | Returns father/mother IDs (from FAMC -> family record)
> **get_ancester_ids*  |  (root_id, generations, branch, individuals, families)  | Collects ancestor IDs for pedigree subset

Pedigree Graph 
> **build_pedigree_edges**  |  (sub_individuals, individuals, families) | Builds parent -> child edges within the subset
> **build_dot_pedigree**  |  node_tbl, ped_edges) | Produces DOT string for DiagrammeR pedigree graph

Relationship Path 
> **make_adjacency**  |  (edge_df) | Converts edge list into adjacency list for traversal
> **bfs_path**  |  (start, goal, adj) | Finds shortest path between two individuals
> **build_dot_path**  |  (node_tbl, edge_df, path_nodes) | DOT string highlighting nodes/edges on the found path

Server Functions
> **filtered_individuals**  |  uses: str_detect(), str_to_lower()
> **pedigree_graph**  |  uses: build_pedigree_edges(), build_dot_pedigree()
> **path_result**  | uses: get_parents(), make_adjacency(), bfs_path()
> **path_graph**  |  uses: build_dot_path()

