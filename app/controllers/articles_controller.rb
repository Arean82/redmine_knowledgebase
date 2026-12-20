class ArticlesController < ApplicationController
  helper :attachments
  include AttachmentsHelper
  helper :knowledgebase
  include KnowledgebaseHelper
  helper :watchers
  include WatchersHelper

  before_action :find_project_by_project_id, :authorize
  before_action :get_article, :except => [:index, :new, :create, :preview, :comment, :tagged, :authored]
  before_action :find_attachments, :only => [:preview]

  accept_api_auth :index, :show, :create, :update, :destroy, :tagged, :authored,
                  :comments, :add_comment, :destroy_comment, :rate,
                  :version, :diff, :revert, :preview

  rescue_from ActionView::MissingTemplate, :with => :force_404
  rescue_from ActiveRecord::RecordNotFound, :with => :force_404

  if ActiveRecord::ConnectionAdapters::Column.respond_to?(:type_cast_for_database)
    ActiveRecord::ConnectionAdapters::Column.send(:alias_method, :type_cast, :type_cast_for_database)
  end

  attr_accessor :section, :section_hash, :text
  helper_method :section, :section_hash, :text

  def index
    summary_limit = redmine_knowledgebase_settings_value(:summary_limit).to_i

    @total_categories = @project.categories.count
    @total_articles = @project.articles.count
    @total_articles_by_me = @project.articles.where(author_id: User.current.id).count

    @categories = @project.categories.where(parent_id: nil).preload(children: { children: { children: :children } })

    @articles_newest = @project.articles.newest(summary_limit)
    @articles_latest = @project.articles.recently_updated(summary_limit)
    @articles_popular = @project.articles.popular(summary_limit)
    @articles_toprated = @project.articles.top_rated(summary_limit)
    @articles_pinned = @project.articles.pinned.order('created_at DESC')

    @tags = @project.articles.tag_counts.sort { |a, b| a.name.downcase <=> b.name.downcase }
    @tags_hash = Hash[@project.articles.tag_counts.map { |tag| [tag.name.downcase, 1] }]

    respond_to do |format|
      format.html
      format.api do
        scope = filtered_articles
        @article_count = scope.count
        @offset, @limit = api_offset_and_limit
        @articles = scope.preload(:category, :author, :updater).offset(@offset).limit(@limit)
      end
      format.csv do
        csv_data = [["ID", "Title", "Category", "Author", "Views", "Created At", "Updated At"]]
        @project.articles.preload(:category, :author).order('id DESC').each do |art|
          csv_data << [art.id, art.title, art.category&.title, art.author&.name, art.view_count, art.created_at, art.updated_at]
        end
        csv_string = csv_data.map { |row| row.map { |col| "\"#{col.to_s.gsub('"', '""')}\"" }.join(',') }.join("\n")
        send_data csv_string, type: 'text/csv; header=present; charset=utf-8', filename: "articles-#{@project.identifier}.csv"
      end
    end
  end

  def authored
    @author_id = params[:author_id]
    scope = @project.articles.where(:author_id => @author_id)
                          .order("#{KbArticle.table_name}.#{sort_column} #{sort_direction}")

    if params[:tag].present?
      @tag = params[:tag]
      @tag_array = *@tag.split(',')
      @tag_hash = Hash[@tag_array.map { |tag| [tag.downcase, 1] }]
      scope = scope.tagged_with(@tag)
    end

    @tags = scope.tag_counts.sort { |a, b| a.name.downcase <=> b.name.downcase }
    @tags_hash = Hash[scope.tag_counts.map { |tag| [tag.name.downcase, 1] }]

    @categories = @project.categories.where(:parent_id => nil)

    respond_to do |format|
      format.html do
        # Pagination of article lists
        @limit = redmine_knowledgebase_settings_value(:articles_per_list_page).to_i
        @article_count = scope.count
        @article_pages = Redmine::Pagination::Paginator.new @article_count, @limit, params['page']
        @offset ||= @article_pages.offset
        @articles = scope.offset(@offset).limit(@limit)
      end
      format.api do
        @article_count = scope.count
        @offset, @limit = api_offset_and_limit
        @articles = scope.preload(:category, :author, :updater).offset(@offset).limit(@limit)
        render :template => 'articles/index'
      end
    end
  end

  def new
    @article = KbArticle.new
    @categories = @project.categories.all
    @default_category = params[:category_id]
    @article.category_id = params[:category_id]
    @article.version = params[:version]

    # Prefill with critical tags
    if redmine_knowledgebase_settings_value(:critical_tags)
      @article.tag_list = redmine_knowledgebase_settings_value(:critical_tags).split(/\s*,\s*/)
    end

    @tags = @project.articles.tag_counts
  end

  def rate
    rating = params[:rating].to_i
    @article.rate rating if rating > 0

    respond_to do |format|
      format.js
      format.api { render_api_ok }
    end
  end

  def create
    attrs = sanitized_article_attributes
    category_id = article_category_id_param

    @article = KbArticle.new
    @article.safe_attributes = attrs
    @article.author_id = User.current.id
    @article.project_id = @project.id
    if category_id.present?
      @article.category_id = @project.categories.find(category_id).id
    end
    @categories = @project.categories.all

    if @article.save
      attach(@article, params[:attachments])
      flash[:notice] = l(:label_article_created, :title => @article.title)
      KbMailer.article_create(User.current, @article).deliver
      respond_to do |format|
        format.html { redirect_to({ :action => 'show', :id => @article.id, :project_id => @project }) }
        format.api do
          render :action => 'show', :status => :created,
                 :location => article_url(@project, @article, :format => params[:format])
        end
      end
    else
      respond_to do |format|
        format.html { render(:action => 'new') }
        format.api  { render_validation_errors(@article) }
      end
    end
  end

  def show
    @article.view request.remote_ip, User.current
    @attachments = @article.attachments.all.sort_by(&:created_on)
    @comments = @article.comments
    @versions = @article.versions.select("id, author_id, version_comments, updated_at, version").order('version DESC')
    @kb_use_thumbs = redmine_knowledgebase_settings_value(:show_thumbnails_for_articles)

    respond_to do |format|
      format.html { render :template => 'articles/show', :layout => !request.xhr? }
      format.api
      format.atom { render_feed(@article, :title => "#{l(:label_article)}: #{@article.title}") }
      format.pdf do
        filename = "article-#{@article.id}-#{@article.title.to_s.parameterize.presence || 'kb'}.pdf"
        send_data(article_to_pdf(@article, @project), :type => 'application/pdf', :filename => filename)
      end
    end
  end

  def edit
    if not @article.editable_by?(User.current)
      render_403
      return false
    end

    @categories = @project.categories.all

    # @page is used when using redmine_wysiwyg_editor plugin to show added attachments in menu
    @page = @article
    # don't keep previous comment
    @article.version_comments = nil
    @article.version = params[:version]
    @tags = @project.articles.tag_counts
    @kb_article_editing = true
    @kb_use_thumbs = redmine_knowledgebase_settings_value(:show_thumbnails_for_articles)

    @text = @article.content
    if params[:section].present?
      @section = params[:section].to_i
      @text, @section_hash = Redmine::WikiFormatting.formatter.new(@text).get_section(@section)
      render_404 if @text.blank?
    end
  end

  def update
    if not @article.editable_by?(User.current)
      render_403
      return false
    end

    attrs = sanitized_article_attributes
    category_id = article_category_id_param
    @categories = @project.categories.all

    @article.updater_id = User.current.id
    @article.version_comments = attrs.delete('version_comments')

    if params[:section].present?
      @section = params[:section].to_i
      @section_hash = params[:section_hash]
      @text = attrs.delete('content')
      @article.content = Redmine::WikiFormatting.formatter.new(@article.content)
                                                .update_section(@section, @text, @section_hash)
    else
      @text = attrs['content']
    end

    @article.safe_attributes = attrs
    if category_id.present?
      @article.category_id = @project.categories.find(category_id).id
    end

    if @article.save
      attach(@article, params[:attachments])
      flash[:notice] = l(:label_article_updated)
      KbMailer.article_update(User.current, @article).deliver
      respond_to do |format|
        format.html { redirect_to(action: 'show', id: @article.id, project_id: @project) }
        format.api  { render_api_ok }
      end
    else
      @tags = @project.articles.tag_counts
      respond_to do |format|
        format.html { render(action: 'edit', id: @article.id) }
        format.api  { render_validation_errors(@article) }
      end
    end
  end

  def comments
    @comments = @article.comments.preload(:author)

    respond_to do |format|
      format.api
    end
  end

  def add_comment
    @comment = Comment.new
    @comment.safe_attributes = comment_attributes
    @comment.author = User.current

    saved = @article.without_locking do
      @comment.commented = @article
      @comment.save
    end

    if saved
      flash[:notice] = l(:label_comment_added)
      KbMailer.article_comment(User.current, @article, @comment).deliver
      respond_to do |format|
        format.html { redirect_to :action => 'show', :id => @article, :project_id => @project }
        format.api do
          render :template => 'articles/comment', :status => :created,
                 :location => article_url(@project, @article, :format => params[:format])
        end
      end
    else
      respond_to do |format|
        format.html { redirect_to :action => 'show', :id => @article, :project_id => @project }
        format.api  { render_validation_errors(@comment) }
      end
    end
  end

  def destroy_comment
    @article.without_locking do
      @article.comments.find(params[:comment_id]).destroy
    end

    respond_to do |format|
      format.html { redirect_to :action => 'show', :id => @article, :project_id => @project }
      format.api  { render_api_ok }
    end
  end

  def destroy

    if not @article.editable_by?(User.current)
      render_403
      return false
    end

    KbMailer.article_destroy(User.current, @article).deliver
    @article.destroy
    flash[:notice] = l(:label_article_removed)
    respond_to do |format|
      format.html { redirect_to({ :controller => 'articles', :action => 'index', :project_id => @project }) }
      format.api  { render_api_ok }
    end
  end

  def add_attachment
    if not @article.editable_by?(User.current)
      render_403
      return false
    end

    attachments = attach(@article, params[:attachments])
    redirect_to({ :action => 'show', :id => @article.id, :project_id => @project })
  end

  def tagged
    @tag = params[:tag].presence || params[:id]
    scope = @project.articles
    scope = scope.tagged_with(@tag) if @tag.present?
    @list = scope.order("#{KbArticle.table_name}.#{sort_column} #{sort_direction}")

    respond_to do |format|
      format.html
      format.api do
        @article_count = @list.count
        @offset, @limit = api_offset_and_limit
        @articles = @list.preload(:category, :author, :updater).offset(@offset).limit(@limit)
        render :template => 'articles/index'
      end
    end
  end

  def preview
    @article = @project.articles.find_by(id: params[:id])

    # page is nil when previewing a new page
    return render_403 unless @article.nil? || @article.editable_by?(User.current)

    if @article
      @attachments += @article.attachments
      @previewed = @article
    end
    @text = params[:article].present? ? params[:article][:text] : params[:text]

    respond_to do |format|
      format.html { render partial: 'common/preview' }
      format.api  { render :template => 'articles/preview' }
    end
  end

  def comment
    @article_id = params[:article_id]

    respond_to do |f|
      f.js
    end
  end

  def version
    @articleversion = @article.content_for_version(params[:version])

    respond_to do |format|
      format.html
      format.api
    end
  end

  def diff
    @diff = @article.diff(params[:version], params[:version_from])
    render_404 unless @diff
    @articleversion = @article.content_for_version(params[:version])

    respond_to do |format|
      format.html
      format.api
    end
  end

  def revert
    if @article.revert_to!(params[:version])
      @article.clear_newer_versions
      respond_to do |format|
        format.html { redirect_to :action => 'show', :id => @article, :project_id => @project }
        format.api  { render :action => 'show' }
      end
    else
      render_404
    end
  end

  private

  # Abstract attachment method to resolve how files should be attached to a model.
  # In newer versions of Redmine, the attach_files functionality was moved
  # from the application controller to the attachment model.
  def attach(target, attachments)
    if Attachment.respond_to?(:attach_files)
      Attachment.attach_files(target, attachments)
      render_attachment_warning_if_needed(target)
    else
      attach_files(target, attachments)
    end
  end

  def filtered_articles
    scope = @project.articles
    if params[:category_id].present?
      category = @project.categories.find(params[:category_id])
      scope = scope.where(:category_id => category.id)
    end
    if params[:tag].present?
      scope = scope.tagged_with(params[:tag])
    end
    if params[:author_id].present?
      scope = scope.where(:author_id => params[:author_id])
    end
    unless params[:pinned].blank?
      pinned = %w[1 true].include?(params[:pinned].to_s.downcase)
      scope = scope.where(:is_pinned => pinned)
    end
    scope.order("#{KbArticle.table_name}.#{sort_column} #{sort_direction}")
  end

  def sanitized_article_attributes
    raw = params[:article]
    return {} if raw.blank?
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    return {} unless raw.is_a?(Hash)

    attrs = {}
    raw.each { |key, value| attrs[key.to_s] = value }
    %w[author_id category_id comments_count project_id updater_id].each do |key|
      attrs.delete(key)
    end
    attrs.delete('is_pinned') unless User.current.allowed_to?(:manage_articles, @project)
    attrs
  end

  def article_category_id_param
    return params[:category_id] if params[:category_id].present?

    raw = params[:article]
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    return nil unless raw.is_a?(Hash)

    value = raw['category_id'] || raw[:category_id]
    value.presence
  end

  def comment_attributes
    raw = params[:comment]
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    attrs = {}
    if raw.is_a?(Hash)
      raw.each { |key, value| attrs[key.to_s] = value }
    end
    if attrs['comments'].blank? && attrs['content'].present?
      attrs['comments'] = attrs.delete('content')
    end
    if attrs['comments'].blank?
      attrs['comments'] = params[:comments].presence || params[:content].presence
    end
    attrs
  end

  def get_article
    @article = @project.articles.find(params[:id])
  end

  def force_404
    render_404
  end
end
