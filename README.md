# Redmine Knowledgebase Plugin

[![Redmine 5.1 / 6.0 / 7.0+](https://img.shields.io/badge/Redmine-5.1%20%7C%206.0%20%7C%207.0%2B-blue.svg)](http://www.redmine.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Ruby 3.2 / 4.0+](https://img.shields.io/badge/Ruby-3.2%20%7C%204.0%2B-red.svg)](https://www.ruby-lang.org)

![](screenshots/tiled-articles-201801.jpg "Screenshot of tiled view option.")

## Overview

This plugin adds professional knowledgebase functionality to the [Redmine](http://www.redmine.org/) project management application.

## Maintainership

This is an independently maintained fork of the original
[southbridgeio/redmine_knowledgebase](https://github.com/southbridgeio/redmine_knowledgebase)
plugin, hosted at:

* **https://github.com/Arean82/redmine_knowledgebase**

The fork is maintained separately from the upstream project: modernization,
Redmine 5.1 / 6.x / 7.0+ compatibility, security hardening, the REST API, and
documentation updates are developed and released here. It is not an upstream
release and is not affiliated with Southbridge.

All original copyright notices and the MIT license are preserved; see
[LICENSE](LICENSE) and [AUTHORS](AUTHORS).

## Recent Changes

* Tiled visual indexes are now supported using thumbnails.
* Articles are better formatted to work with more themes.
* Tag logic is improved and critical tags can be defined easily.
* Email notifications are better formatted.
* Bug fixes.
* REST API for articles, categories, comments, ratings, and article history
  (`.json` and `.xml`), with offset/limit pagination and permission checks.
* Article version history is exposed through the API (read, diff, revert).
* Configurable featured/pinned articles and CSV article export.
* PDF article export with formatted tables, attachments, and dynamic naming.
* Configurable global top-menu knowledgebase overview across projects.
* Cross-project category references rejected on create/update.
* Knowledgebase route helpers corrected so overview, article index, and
  category pages render without missing-route errors.

## Warnings

This version of the plugin is adapted for Redmine 5.1 (Rails 6.1.7.6), Redmine 6.x, and Redmine 7.0+ and won't work on earlier Redmine versions.

## Introduction

[![Join the chat at https://gitter.im/alexbevi/redmine_knowledgebase](https://badges.gitter.im/Join%20Chat.svg)](https://gitter.im/alexbevi/redmine_knowledgebase?utm_source=badge&utm_medium=badge&utm_campaign=pr-badge&utm_content=badge)

<a href="http://www.packtpub.com/redmine-plugin-extension-and-development/book" target ="_blank">
<img align="right" src="http://www.alexbevi.com/images/8748OS_mockupcover_normal_0.jpg" alt="Redmine Plugin Extension and Development">
</a>

[Redmine](http://www.redmine.org) is just plain awesome, and has proven to provide 90% of the functionality I need. The one feature that was missing was a usable knowledgebase component. I've looked at some of the open source solutions available, but couldn't find anything that fit my needs exactly. Seeing as Redmine is so easily extended, I figured why not create it for this platform instead of starting yet another project from scratch :P

**SHAMELESS PLUG** This plugin is discussed in [Redmine Plugin Extension and Development](http://www.packtpub.com/redmine-plugin-extension-and-development/book), which is now available from Packt Publishing.

## Features

* **Article Versioning & Audit Trail**: Full revision tracking with side-by-side visual diffs and 1-click version rollback.
* **Email Notifications & Atom Feeds**: Automatic notification emails to watchers upon article creation, modification, or comments.
* **Hierarchical Categorization**: Unlimited nested categories with ordering and jump-to navigation.
* **Article Ratings & Comments**: Community ratings and feedback discussions per article.
* **File & Image Attachments**: Inline previews and document downloads.
* **Article Tagging & Filtering**: Flexible tag clouds and tag-based filtering.
* **Visual Indexes with Thumbnails**: Grid or tiled visual overview for article indexes.
* **Project-Based Permissions**: Granular roles and permissions controlling read, write, comment, rate, and category management.
* **Redmine Core Quick Search Integration**: Articles are indexed and searchable via Redmine's global top-right search box.
* **REST API Endpoints**: Programmatic access (`.json` and `.xml`) for the overview, articles, categories, comments, ratings, and article history, with offset/limit pagination and Redmine permission checks.
* **Global Top-Menu Overview**: Optional top-level navigation tab displaying knowledgebases across all projects.
* **PDF Export**: Generate article PDF documents with formatted tables, attachments, and dynamic naming.

## Installation

To install the knowledgebase, execute the following commands from the root of your redmine directory, assuming that your RAILS_ENV enviroment variable is set to "production":

    git clone https://github.com/Arean82/redmine_knowledgebase.git plugins/redmine_knowledgebase
    bundle install
    bundle exec rake redmine:plugins:migrate NAME=redmine_knowledgebase RAILS_ENV=production

More information on installing Redmine plugins can be found here: [http://www.redmine.org/wiki/redmine/Plugins](http://www.redmine.org/wiki/redmine/Plugins "Redmine Plugins")

After the plugin is installed and the db migration completed, you will
need to restart Redmine for the plugin to be available.

### Updating from v2.3.0 (Should work for all 2.x versions but has not been tested)

To update redmine from v2.3.0 to 3.0+ you will first want to delete ``redmine_knowledgebase`` from the the ``/plugins`` and ``/public/plugin_assets`` directories.

Once those two directories have been removed, run the following commands (as though you were performing a fresh installation):

    git clone https://github.com/Arean82/redmine_knowledgebase.git plugins/redmine_knowledgebase
    bundle install
    bundle exec rake redmine:plugins:migrate NAME=redmine_knowledgebase RAILS_ENV=production

Upon restarting Redmine, the Knowledgebase entry will no longer appear as a [:top_menu](http://www.redmine.org/projects/redmine/wiki/Plugin_Tutorial#Extending-menus) entry.

The knowledgebase is now project-specific, and therefore must be included in at least one project to work properly. If you wish to use it like v2.x, you can make a [public project](http://www.redmine.org/projects/redmine/wiki/RedmineProjectSettings#General-settings) that will only be used to store knowledgebase articles.

You will need to go into your database now and change the ``kb_articles`` and ``kb_categories`` ``project_id`` to the project id of the knowledgebase project you just created.

You can find the id in the projects table.

To generate the full project list from the command line, you can run the following from the root of your Redmine installation:

```ruby
rails runner "Project.all.map { |p| puts \"#{p.id}\t#{p.name}\" }"
```

This will produce a list similar to:

    3    Plugin Development
    4    KB 2.x
    5    Global

If you want to move all existing categories to the above "Global" project, you could do this via:

```ruby
rails runner "KbCategory.all.each { |c| c.project_id = 5; c.save }"
```

And to move all articles to this project:

```ruby
rails runner "KbArticle.all.each { |a| a.project_id = 5; a.save }"
```

### Upgrading an existing installation

1.  Open a command line to the root of your Redmine directory
2.  Update your Git copy:

    git pull

3.  Update the database:

    bundle exec rake redmine:plugins:migrate NAME=redmine_knowledgebase RAILS_ENV=production

4.  Restart Redmine

## Usage

### Permissions

Ensure that appropriate permissions have been established:

* **Administration** -> **Roles and permissions** -> **Permissions report**
* Under the **Knowledgebase** heading, assign permissions to roles

### Project Module

To enable the Knowledgebase for a project:

* Go to **Project** -> **Settings** -> **Modules**
* Check the box next to **Knowledgebase** and click **Save**

### Creating a Category

Categories can be created at the project or global level, depending on the permissions of the current user.

* Click on the **Knowledgebase** navigation tab.
* In the right hand sidebar, click on **New Category**
* Enter a title for the category, and a description.
* Click on **Create**

### Creating an Article

Articles are created at the category level.

* Open the Category that the article will belong to.
* Click on **New Article** in the right hand sidebar.

Fill in the following fields:

* **Title** - give the article a relevant title

* **Summary** - a short summary of what the article is about. This shows under
  the article on the category or sub-category main page.

* **Content** - the content of the article. The Content section uses the
  Redmine Wiki formatting syntax, so anything that is possible in the
  Redmine Wiki is possible here.

* **Tags** - add tags to the article Separate tags or tag groups with commas. Global tag search is currently not implemented, but is in development. Tag search is currently only available at the Article level.

* **Change Comments** - This field enables you to record the changes made to the article each time you edit it. This comment, along with the date, time, and author/updater, will show in the article history table at the top of each article.

* **Files** - attach any files or images to the article, along with an optional description. Note that the maximum size of the files or images that can be uploaded is 5MB.

Click on **Create** to add the article. Click on **Preview** to see how the article content will look and make any necessary changes before creating the article.

#### Managing Articles

Once you click on **Create** to add the article, the article is displayed. This page shows the title, summary and content of the article, the creator (Added by username), how long ago the article was created, and how many times it has been viewed.

You can also Edit or Delete the article, as well as rate the article. Clicking on any of the tags in the Tags section will search for any other articles with the same tags.

You can also comment on an article by clicking on Add a comment.

When editing the article, you will once again be able to enter a change comment as to what changed with this version of the article. This is useful to others who may be watching the article, and will allow them to get a brief idea of what change you made. They will also be able to see previous versions of the article if you allow them to, view highlighted differences between them, and revert to previous versions, if they have permission.

If you **Watch** the article, you will receive email notifications if the article is updated, deleted, or a comment is added. You can also watch an entire category, to be notified if any document in that category is created, edited, deleted, or commented on. You can also subscribe to atom feeds on article categories.

#### Using Wiki Macros

You can easily create links to articles and categories from issues or Wiki pages using the macros.

4 macros are available so far:

* `{{kb(<article_id>)}}` will render a link to the "kb#<article_id>" format. (It may change according to your locale).
* `{{article_id(<article_id>)}}`, identical to the kb macro, will render a link to the "kb#<article_id>" format.
* `{{article(<article_id>)}}` will render a link to the "kb#<article_id>: <article_title>" format.
* `{{category(<category_id>)}}` will render a link to the "<category_title>" format, only renders the title of the category.

### Knowledgebase Home Page

Now that categories and articles have been created, the home page of the Knowledgebase will show lists of *Recently Updated Articles*, *Most Popular Articles*, and *Top Rated Articles*. You can adjust permissions to enable users to view these lists, or change how many documents are displayed in these lists. You can use this page to help navigate the Knowledgebase, as well as using the *Jump to Category* drop down menu or the *Browse by Category* menu on the right of the screen. You can reach this page from anywhere inside the Knowledgebase by clicking on the Home link.

## REST API

The plugin exposes a REST API for the overview, articles, categories,
comments, ratings, and article history. Responses are available in both
`.json` and `.xml`; append the extension to the URL or send the matching
`Accept` header.

### Enabling and authentication

* Enable Redmine's REST API: **Administration** → **Settings** → **API** →
  **Enable REST web service**.
* Authenticate with an API key (`X-Redmine-API-Key` header or `key` parameter),
  HTTP Basic (username/password or API key), or OAuth2.
* All API endpoints respect the Knowledgebase permissions configured under
  **Administration** → **Roles and permissions** and require the
  **Knowledgebase** module to be enabled on the project.
* Unauthenticated requests receive `401`; authenticated users without the
  required permission receive `403`; unknown or out-of-project resources
  receive `404`; validation failures receive `422` with an `errors` array.

### Endpoints

| Method | Path | Permission | Description |
|---|---|---|---|
| GET | `/knowledgebase` | `view_kb_articles` | Overview of accessible knowledgebases (API clients never receive the single-project redirect) |
| GET | `/projects/:project_id/knowledgebase/articles` | `view_kb_articles` | List articles; supports `offset`, `limit`, `category_id`, `tag`, `author_id`, `pinned`, `sort`, `direction` |
| GET | `/projects/:project_id/knowledgebase/articles/:id` | `view_kb_articles` | Show an article; supports `include=attachments,comments,versions` |
| POST | `/projects/:project_id/knowledgebase/articles` | `create_articles` | Create an article; returns `201` with `Location` |
| PATCH/PUT | `/projects/:project_id/knowledgebase/articles/:id` | `edit_articles`, `manage_articles`, or `manage_own_articles` (own articles) | Update an article; returns `204` |
| DELETE | `/projects/:project_id/knowledgebase/articles/:id` | `manage_articles` or `manage_own_articles` (own articles) | Delete an article; returns `204` |
| GET | `/projects/:project_id/knowledgebase/articles/tagged` | `view_kb_articles` | List articles by `tag` (same shape as the index) |
| GET | `/projects/:project_id/knowledgebase/articles/authored` | `view_kb_articles` | List articles by `author_id` (same shape as the index) |
| GET | `/projects/:project_id/knowledgebase/articles/:id/comments` | `view_kb_articles` | List comments on an article |
| POST | `/projects/:project_id/knowledgebase/articles/:id/comments` | `comment_and_rate_articles` | Add a comment; returns `201` with `Location` |
| DELETE | `/projects/:project_id/knowledgebase/articles/:id/comments/:comment_id` | `manage_articles_comments` or `manage_articles` | Delete a comment; returns `204` |
| POST | `/projects/:project_id/knowledgebase/articles/:id/rate` | `comment_and_rate_articles` | Rate an article (`rating` 1–5); returns `204` |
| GET | `/projects/:project_id/knowledgebase/articles/:id/version` | `view_article_history` | Show a specific article version (`version` parameter) |
| GET | `/projects/:project_id/knowledgebase/articles/:id/diff/:version` | `view_article_history` | Show the diff for a version (`version_from` parameter) |
| POST | `/projects/:project_id/knowledgebase/articles/:id/revert` | `manage_article_history` | Revert to `version`; returns `200` with the article body |
| GET | `/projects/:project_id/knowledgebase/categories` | `view_kb_articles` | List categories in tree order |
| GET | `/projects/:project_id/knowledgebase/categories/:id` | `view_kb_articles` | Show a category |
| POST | `/projects/:project_id/knowledgebase/categories` | `create_article_categories` | Create a category; returns `201` with `Location` |
| PATCH/PUT | `/projects/:project_id/knowledgebase/categories/:id` | `manage_article_categories` | Update a category; returns `204` |
| DELETE | `/projects/:project_id/knowledgebase/categories/:id` | `manage_article_categories` | Delete an empty category; returns `204`, or `422` when it has subcategories or articles |

The article index also supports `.csv` export for HTML clients.

### Pagination

Article lists return pagination metadata in both formats:

| Field | Meaning |
|---|---|
| `total_count` | Number of matching articles |
| `offset` | Offset used for this page |
| `limit` | Maximum number of articles returned (default 25, max 100) |

Use `offset` and `limit` (or `page`) to page through results. Suppress the
metadata by sending `nometa=1` or the `X-Redmine-Nometa` header.

### Article fields

| Field | Notes |
|---|---|
| `id`, `title`, `summary` | Basic article fields |
| `content` | Included on show; omitted from the list |
| `project`, `category`, `author`, `updater` | Nested objects (`project{id,name}`, `category{id,title}`, `{id,name}`) |
| `is_pinned`, `version`, `comments_count` | Current state |
| `rating`, `rating_count` | Average rating and number of votes |
| `tags` | Array of tag names |
| `created_on`, `updated_on` | ISO 8601 timestamps |
| `attachments`, `comments`, `versions` | Only when requested with `include=` |

### Category fields

`id`, `project{id,name}`, `title`, `description`, `parent_id`, `lft`, `rgt`,
`created_on`, `updated_on`; `articles_count` is added on show.

### Overview fields

`total_articles`, `total_categories`, `projects[]` (`id`, `identifier`, `name`),
and `recent_articles[]` (`id`, `title`, `project{id,name}`, `created_on`).

### Comment fields

`id`, `author{id,name}`, `comments`, `created_on`, `updated_on`.

### Version and diff fields

* Version: `article_id`, `number`, `title`, `summary`, `content`,
  `version_comments`, `author{id,name}`, `created_on`, `updated_on`.
* Diff: `article_id`, `from` and `to` version objects, and an `html` diff.

### Examples

List the first page of articles as JSON:

```bash
curl -H "X-Redmine-API-Key: YOUR_API_KEY" \
  "https://redmine.example.com/projects/ecookbook/knowledgebase/articles.json?offset=0&limit=25"
```

Create an article from a JSON body:

```bash
curl -X POST \
  -H "X-Redmine-API-Key: YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"article":{"title":"API article","summary":"Created via API","content":"Body text","category_id":1}}' \
  "https://redmine.example.com/projects/ecookbook/knowledgebase/articles.json"
```

Add a comment:

```bash
curl -X POST \
  -H "X-Redmine-API-Key: YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"comment":{"comments":"Thanks for the article"}}' \
  "https://redmine.example.com/projects/ecookbook/knowledgebase/articles/1/comments.json"
```

The article `category_id` must belong to the same project; a category from
another project is rejected with `404`. Server-managed fields (`project_id`,
`author_id`, `updater_id`, `comments_count`) and `category_id` supplied in the
article payload are ignored or resolved within the project.

### About

* Released under the MIT license.  See LICENSE file.
* Copyright (c) 2010-2016 Alex Bevilacqua, original author.
* Modifications (c) 2016-2018 Rob Spearman.
* Redmine 5 adaptation (c) 2018 Southbridge
* Upgraded, modernized, and maintained separately by Arean Narrayan (https://github.com/Arean82)
  at https://github.com/Arean82/redmine_knowledgebase

This plugin would not be possible without the many contributions from the community. See [AUTHORS](https://github.com/alexbevi/redmine_knowledgebase/blob/master/AUTHORS) for the full list.
