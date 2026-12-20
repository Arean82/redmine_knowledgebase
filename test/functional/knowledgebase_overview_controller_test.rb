require File.expand_path('../test_helper', __dir__)

class KnowledgebaseOverviewControllerTest < Redmine::ApiTest::Base
  def setup
    super
    User.current = nil
    @project = Project.find(1)
    @project.enabled_module_names = (@project.enabled_module_names + ['knowledgebase']).uniq
    @project.save!
    Role.find(1).add_permission!(:view_kb_articles)
    Role.find(2).add_permission!(:view_kb_articles)

    @category = KbCategory.create!(:title => 'Category 1', :project_id => @project.id)
    @article = KbArticle.create!(
      :title => 'Article 1', :content => 'Content 1',
      :category_id => @category.id, :project_id => @project.id,
      :author_id => User.find(2).id
    )
  end

  def auth
    credentials('jsmith')
  end

  test "GET knowledgebase.json returns the overview for a single accessible project" do
    get '/knowledgebase.json', :headers => auth
    assert_response :success
    assert_equal 'application/json', response.media_type

    data = response_data
    assert_equal 1, data['total_articles']
    assert_equal 1, data['total_categories']
    assert_equal 1, data['projects'].size
    assert_equal @project.identifier, data['projects'].first['identifier']
    assert_equal 1, data['recent_articles'].size
    assert_equal @article.id, data['recent_articles'].first['id']
  end

  test "GET knowledgebase.xml returns the overview for a single accessible project" do
    get '/knowledgebase.xml', :headers => auth
    assert_response :success
    assert_equal 'application/xml', response.media_type

    assert_select 'overview > total_articles', :text => '1'
    assert_select 'overview > total_categories', :text => '1'
    assert_select 'overview projects project identifier', :text => @project.identifier
    assert_select 'overview recent_articles article id', :text => @article.id.to_s
  end

  test "GET knowledgebase.json returns all accessible projects" do
    other_project = Project.find(2)
    other_project.enabled_module_names = (other_project.enabled_module_names + ['knowledgebase']).uniq
    other_project.save!
    other_category = KbCategory.create!(:title => 'Other category', :project_id => other_project.id)
    KbArticle.create!(
      :title => 'Other article', :content => 'Other content',
      :category_id => other_category.id, :project_id => other_project.id,
      :author_id => User.find(2).id
    )

    get '/knowledgebase.json', :headers => auth
    assert_response :success
    data = response_data
    assert_equal 2, data['total_articles']
    assert_equal 2, data['total_categories']
    assert_equal 2, data['projects'].size
  end

  test "GET knowledgebase.json requires authentication" do
    get '/knowledgebase.json'
    assert_response :forbidden
  end
end
