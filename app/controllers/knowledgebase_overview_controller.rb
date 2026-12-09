class KnowledgebaseOverviewController < ApplicationController
  accept_api_auth :index

  def index
    accessible_projects = Project.allowed_to(User.current, :view_kb_articles)
    
    if accessible_projects.empty?
      render_403
      return false
    end

    # If only 1 project has knowledgebase, directly open it. A JSON client
    # always receives the overview, because a redirect would hide the summary.
    if accessible_projects.count == 1 && !request.format.json?
      redirect_to project_articles_path(accessible_projects.first)
      return
    end

    @projects = accessible_projects
    @total_articles = KbArticle.where(project_id: accessible_projects.map(&:id)).count
    @total_categories = KbCategory.where(project_id: accessible_projects.map(&:id)).count
    @recent_articles = KbArticle.where(project_id: accessible_projects.map(&:id))
                                .order('created_at DESC')
                                .limit(10)

    respond_to do |format|
      format.html
      format.json do
        render json: {
          total_articles: @total_articles,
          total_categories: @total_categories,
          projects: @projects.map { |project| { id: project.id, identifier: project.identifier, name: project.name } },
          recent_articles: @recent_articles.map do |article|
            { id: article.id, title: article.title, project_id: article.project_id, created_at: article.created_at }
          end
        }
      end
    end
  end
end
