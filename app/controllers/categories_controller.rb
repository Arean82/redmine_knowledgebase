class CategoriesController < ApplicationController
  menu_item :articles
  helper :knowledgebase
  include KnowledgebaseHelper
  helper :watchers
  include WatchersHelper

  before_action :find_project_by_project_id, :authorize
  before_action :get_category, :only => [:show, :edit, :update, :destroy, :index]
  accept_api_auth :index, :show, :create, :update, :destroy
  respond_to?(:accept_atom_auth) ? accept_atom_auth(:show) : accept_rss_auth(:show)

  rescue_from ActiveRecord::RecordNotFound, :with => :force_404

  def index

    @articles = @project.articles.order("#{sort_column} #{sort_direction}")

    prepare

    respond_to do |format|
      format.html { render :template => 'categories/index', :layout => !request.xhr? }
      format.api do
        @categories = @project.categories.order(:lft)
      end
    end

  end

  def show

    @articles = @category.articles.order("#{sort_column} #{sort_direction}")

    prepare

    @tags = @articles.tag_counts.sort { |a, b| a.name.downcase <=> b.name.downcase }

    respond_to do |format|
      format.html { render :template => 'categories/show', :layout => !request.xhr? }
      format.api
      format.atom { render_feed(@articles, :title => "#{l(:knowledgebase_title)}: #{l(:label_category)}: #{@category.title}") }
    end

  end

  def new
    @category = KbCategory.new
    @parent_id = params[:parent_id]
    @categories=@project.categories.all
  end

  def create
    attrs = sanitized_category_attributes
    parent_id = category_parent_id_param
    parent = nil
    if !root_category_param? && parent_id.present?
      parent = @project.categories.find(parent_id)
    end

    @category = KbCategory.new
    @category.safe_attributes = attrs
    @category.project_id = @project.id
    if @category.save
      @category.move_to_child_of(parent) if parent

      flash[:notice] = l(:label_category_created, :title => @category.title)
      respond_to do |format|
        format.html { redirect_to({ :action => 'show', :id => @category.id, :project_id => @project }) }
        format.api do
          render :action => 'show', :status => :created,
                 :location => category_url(@project, @category, :format => params[:format])
        end
      end
    else
      respond_to do |format|
        format.html { render(:action => 'new') }
        format.api  { render_validation_errors(@category) }
      end
    end
  end

  def edit
    @parent_id = @category.parent_id
    @categories=@project.categories.all
  end

  def destroy
    @categories = @project.categories.all

    # Do not allow deletion of categories with existing subcategories
    @subcategories = @project.categories.where(:parent_id => @category.id)

    if @subcategories.size != 0
      @articles = @category.articles.all
      respond_to do |format|
        format.html do
          flash[:error] = l(:label_category_has_subcategory_cannot_delete)
          render(:action => 'show')
        end
        format.api { render_api_errors(l(:label_category_has_subcategory_cannot_delete)) }
      end
    elsif @category.articles.size != 0
      @articles = @category.articles.all
      respond_to do |format|
        format.html do
          flash[:error] = l(:label_category_not_empty_cannot_delete)
          render(:action => 'show')
        end
        format.api { render_api_errors(l(:label_category_not_empty_cannot_delete)) }
      end
    else
      @category.destroy
      flash[:notice] = l(:label_category_deleted)
      respond_to do |format|
        format.html { redirect_to({ :controller => :articles, :action => 'index', :project_id => @project}) }
        format.api  { render_api_ok }
      end
    end
  end

  def update
    attrs = sanitized_category_attributes
    parent_id = category_parent_id_param
    @category.safe_attributes = attrs

    if root_category_param?
      @category.move_to_root
    elsif parent_id.present?
      @category.move_to_child_of(@project.categories.find(parent_id))
    end

    if @category.save
      flash[:notice] = l(:label_category_updated)
      respond_to do |format|
        format.html { redirect_to({ :action => 'show', :id => @category.id, :project_id => @project }) }
        format.api  { render_api_ok }
      end
    else
      respond_to do |format|
        format.html { render :action => 'edit' }
        format.api  { render_validation_errors(@category) }
      end
    end
  end

#######
private
#######

  def sanitized_category_attributes
    raw = params[:category]
    return {} if raw.blank?
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    return {} unless raw.is_a?(Hash)

    attrs = {}
    raw.each { |key, value| attrs[key.to_s] = value }
    attrs.delete('project_id')
    attrs.delete('parent_id')
    attrs
  end

  def category_parent_id_param
    return params[:parent_id] if params[:parent_id].present?

    raw = params[:category]
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    return nil unless raw.is_a?(Hash)

    value = raw['parent_id'] || raw[:parent_id]
    value.presence
  end

  def root_category_param?
    %w[yes 1 true].include?(params[:root_category].to_s.downcase)
  end

  def get_category
    if params[:id] != nil
      @category = @project.categories.find(params[:id])
    end
  end

  def force_404
    render_404
  end

  def prepare

    if params[:tag]
      @tag = params[:tag]
      @tag_array = *@tag.split(',')
      @tag_hash = Hash[ @tag_array.map{ |tag| [tag.downcase, 1] } ]
      @articles = KbArticle.where(id: @articles.tagged_with(@tag).map(&:id))
    end

    @tags = @articles.tag_counts.sort { |a, b| a.name.downcase <=> b.name.downcase }
    @tags_hash = Hash[ @articles.tag_counts.map{ |tag| [tag.name.downcase, 1] } ]

    # Pagination of article lists
    @limit = redmine_knowledgebase_settings_value( :articles_per_list_page).to_i
    @article_count = @articles.count
    @article_pages = Redmine::Pagination::Paginator.new @article_count, @limit, params['page']
    @offset ||= @article_pages.offset
    @articles = @articles.preload(:author).with_rating.offset(@offset).limit(@limit)

    @categories = @project.categories.where(:parent_id => nil).preload(children: { children: { children: :children } })
  end
end
