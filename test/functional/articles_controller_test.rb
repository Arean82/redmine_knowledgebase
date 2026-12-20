require File.expand_path('../test_helper', __dir__)

class ArticlesControllerTest < Redmine::ApiTest::Base
  ALL_KB_PERMISSIONS = [
    :view_kb_articles,
    :comment_and_rate_articles,
    :create_articles,
    :edit_articles,
    :manage_articles,
    :manage_own_articles,
    :manage_articles_comments,
    :create_article_categories,
    :manage_article_categories,
    :view_article_history,
    :manage_article_history
  ].freeze

  def setup
    super
    User.current = nil
    @project = Project.find(1)
    @project.enabled_module_names = (@project.enabled_module_names + ['knowledgebase']).uniq
    @project.save!
    Role.find(1).add_permission!(*ALL_KB_PERMISSIONS)
    Role.find(2).add_permission!(:view_kb_articles)

    @category = KbCategory.create!(:title => 'Category 1', :description => 'Description 1', :project_id => @project.id)
    @subcategory = KbCategory.create!(:title => 'Subcategory', :project_id => @project.id)
    @subcategory.move_to_child_of(@category)
    @article = KbArticle.create!(
      :title => 'Article 1', :summary => 'Summary 1', :content => 'Content 1',
      :category_id => @category.id, :project_id => @project.id,
      :author_id => User.find(2).id
    )

    @other_project = Project.find(2)
    @other_project.enabled_module_names = (@other_project.enabled_module_names + ['knowledgebase']).uniq
    @other_project.save!
    @other_category = KbCategory.create!(:title => 'Other category', :project_id => @other_project.id)
    @other_article = KbArticle.create!(
      :title => 'Other article', :content => 'Other content',
      :category_id => @other_category.id, :project_id => @other_project.id,
      :author_id => User.find(1).id
    )
  end

  def api_path(path)
    "/projects/#{@project.identifier}/knowledgebase#{path}"
  end

  def auth
    credentials('jsmith')
  end

  def create_extra_article(attrs = {})
    KbArticle.create!({
      :title => 'Article 2', :summary => 'Summary 2', :content => 'Content 2',
      :category_id => @subcategory.id, :project_id => @project.id,
      :author_id => User.find(3).id
    }.merge(attrs))
  end

  %w[json xml].each do |format|
    test "GET articles.#{format} returns articles with metadata" do
      get "#{api_path('/articles')}.#{format}", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type

      if format == 'json'
        data = response_data
        assert_equal 25, data['limit']
        assert_equal 0, data['offset']
        assert_equal 1, data['total_count']
        assert_kind_of Array, data['articles']
        assert_equal 1, data['articles'].size
        article = data['articles'].first
        assert_equal @article.id, article['id']
        assert_equal 'Article 1', article['title']
        assert_equal @category.id, article['category']['id']
        assert_equal User.find(2).name, article['author']['name']
        assert article.key?('created_on')
        assert article.key?('updated_on')
      else
        assert_select 'articles[type=array][total_count="1"][offset="0"][limit="25"]'
        assert_select 'articles article id', :text => @article.id.to_s
        assert_select 'articles article title', :text => 'Article 1'
      end
    end

    test "GET article.#{format} returns the article" do
      get "#{api_path("/articles/#{@article.id}")}.#{format}", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type

      if format == 'json'
        data = response_data
        article = data['article']
        assert_equal @article.id, article['id']
        assert_equal 'Article 1', article['title']
        assert_equal 'Summary 1', article['summary']
        assert_equal 'Content 1', article['content']
        assert_equal @category.id, article['category']['id']
        assert_equal User.find(2).name, article['author']['name']
      else
        assert_select 'article > id', :text => @article.id.to_s
        assert_select 'article > title', :text => 'Article 1'
        assert_select 'article > content', :text => 'Content 1'
      end
    end

    test "POST articles.#{format} creates an article" do
      assert_difference 'KbArticle.count' do
        post(
          "#{api_path('/articles')}.#{format}",
          :params => {
            :article => {
              :title => 'New API article',
              :summary => 'New summary',
              :content => 'New content',
              :category_id => @subcategory.id
            }
          },
          :headers => auth
        )
      end
      assert_response :created
      assert_equal "application/#{format}", response.media_type
      assert response.headers['Location'].present?

      article = KbArticle.order(:id).last
      assert_equal 'New API article', article.title
      assert_equal @project.id, article.project_id
      assert_equal @subcategory.id, article.category_id
      assert_equal User.find(2).id, article.author_id
    end

    test "POST articles.#{format} with invalid attributes returns errors" do
      assert_no_difference 'KbArticle.count' do
        post(
          "#{api_path('/articles')}.#{format}",
          :params => {:article => {:title => '', :content => 'Body', :category_id => @category.id}},
          :headers => auth
        )
      end
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
    end

    test "PATCH article.#{format} updates the article" do
      patch(
        "#{api_path("/articles/#{@article.id}")}.#{format}",
        :params => {:article => {:title => 'Updated title', :content => 'Updated content'}},
        :headers => auth
      )
      assert_response :no_content
      @article.reload
      assert_equal 'Updated title', @article.title
      assert_equal 'Updated content', @article.content
      assert_equal User.find(2).id, @article.updater_id
    end

    test "PATCH article.#{format} with invalid attributes returns errors" do
      patch(
        "#{api_path("/articles/#{@article.id}")}.#{format}",
        :params => {:article => {:title => ''}},
        :headers => auth
      )
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
      assert_equal 'Article 1', @article.reload.title
    end

    test "DELETE article.#{format} deletes the article" do
      assert_difference 'KbArticle.count', -1 do
        delete "#{api_path("/articles/#{@article.id}")}.#{format}", :headers => auth
      end
      assert_response :no_content
    end
  end

  test "GET articles.json supports offset and limit" do
    create_extra_article
    get "#{api_path('/articles')}.json?offset=1&limit=1", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 2, data['total_count']
    assert_equal 1, data['offset']
    assert_equal 1, data['limit']
    assert_equal 1, data['articles'].size
    assert_equal 'Article 2', data['articles'].first['title']
  end

  test "GET articles.xml supports offset and limit" do
    create_extra_article
    get "#{api_path('/articles')}.xml?offset=1&limit=1", :headers => auth
    assert_response :success
    assert_select 'articles[type=array][total_count="2"][offset="1"][limit="1"]'
    assert_select 'articles article', 1
  end

  test "GET articles.json filters by category" do
    create_extra_article
    get "#{api_path('/articles')}.json?category_id=#{@subcategory.id}", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 1, data['total_count']
    assert_equal @subcategory.id, data['articles'].first['category']['id']
  end

  test "GET articles.json filters by author" do
    create_extra_article
    get "#{api_path('/articles')}.json?author_id=#{User.find(3).id}", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 1, data['total_count']
    assert_equal User.find(3).id, data['articles'].first['author']['id']
  end

  test "GET articles.json filters pinned articles" do
    pinned = create_extra_article(:title => 'Pinned', :is_pinned => true)
    get "#{api_path('/articles')}.json?pinned=true", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 1, data['total_count']
    assert_equal pinned.id, data['articles'].first['id']
    assert_equal true, data['articles'].first['is_pinned']
  end

  test "GET articles.json filters by tag" do
    tagged = create_extra_article(:title => 'Tagged', :tag_list => 'ruby')
    get "#{api_path('/articles')}.json?tag=ruby", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 1, data['total_count']
    assert_equal tagged.id, data['articles'].first['id']
    assert_equal ['ruby'], data['articles'].first['tags']
  end

  test "GET tagged articles returns tagged articles for both formats" do
    tagged = create_extra_article(:title => 'Tagged', :tag_list => 'ruby')
    %w[json xml].each do |format|
      get "#{api_path('/articles/tagged')}.#{format}?tag=ruby", :headers => auth
      assert_response :success
      if format == 'json'
        data = response_data
        assert_equal 1, data['total_count']
        assert_equal tagged.id, data['articles'].first['id']
      else
        assert_select 'articles article id', :text => tagged.id.to_s
      end
    end
  end

  test "GET authored articles returns authored articles for both formats" do
    %w[json xml].each do |format|
      get "#{api_path('/articles/authored')}.#{format}?author_id=#{User.find(2).id}", :headers => auth
      assert_response :success
      if format == 'json'
        data = response_data
        assert_equal 1, data['total_count']
        assert_equal @article.id, data['articles'].first['id']
      else
        assert_select 'articles article id', :text => @article.id.to_s
      end
    end
  end

  test "GET article.json include comments and versions" do
    @article.update!(:content => 'Content 2')
    @article.comments.create!(:author_id => User.find(2).id, :comments => 'A comment')

    get "#{api_path("/articles/#{@article.id}")}.json?include=comments,versions", :headers => auth
    assert_response :success
    data = response_data
    assert_equal 1, data['article']['comments'].size
    assert_equal 'A comment', data['article']['comments'].first['comments']
    assert_equal @article.versions.count, data['article']['versions'].size
  end

  test "POST articles.json accepts attachment upload tokens" do
    set_tmp_attachments_directory
    attachment = Attachment.create!(:file => uploaded_test_file('testfile.txt', 'text/plain'), :author_id => 2)
    assert_difference 'KbArticle.count' do
      post(
        "#{api_path('/articles')}.json",
        :params => {
          :article => {:title => 'Article with attachment', :content => 'Body', :category_id => @category.id},
          :attachments => [{:token => attachment.token, :filename => 'testfile.txt', :content_type => 'text/plain'}]
        },
        :headers => auth
      )
    end
    assert_response :created
    article = KbArticle.order(:id).last
    assert_equal 1, article.attachments.count
    assert_equal 'testfile.txt', article.attachments.first.filename
  end

  test "POST articles.json accepts a raw JSON body" do
    payload = {:article => {:title => 'Raw JSON', :content => 'Body', :category_id => @category.id}}.to_json
    assert_difference 'KbArticle.count' do
      post(
        "#{api_path('/articles')}.json",
        :params => payload,
        :headers => {'CONTENT_TYPE' => 'application/json'}.merge(auth)
      )
    end
    assert_response :created
    assert_equal 'Raw JSON', KbArticle.order(:id).last.title
  end

  test "POST articles ignores client supplied project_id and author_id" do
    assert_difference 'KbArticle.count' do
      post(
        "#{api_path('/articles')}.json",
        :params => {
          :article => {
            :title => 'Owned by current user', :content => 'Body', :category_id => @category.id,
            :project_id => @other_project.id, :author_id => User.find(1).id
          }
        },
        :headers => auth
      )
    end
    assert_response :created
    article = KbArticle.order(:id).last
    assert_equal @project.id, article.project_id
    assert_equal User.find(2).id, article.author_id
  end

  test "POST articles strips is_pinned without manage_articles permission" do
    Role.find(2).add_permission!(:create_articles)
    post(
      "#{api_path('/articles')}.json",
      :params => {:article => {:title => 'Not pinned', :content => 'Body', :category_id => @category.id, :is_pinned => true}},
      :headers => credentials('dlopper', 'foo')
    )
    assert_response :created
    assert_equal false, KbArticle.order(:id).last.is_pinned
  end

  test "POST articles rejects a category from another project" do
    assert_no_difference 'KbArticle.count' do
      post(
        "#{api_path('/articles')}.json",
        :params => {:article => {:title => 'Cross project', :content => 'Body', :category_id => @other_category.id}},
        :headers => auth
      )
    end
    assert_response :not_found
  end

  test "PATCH article rejects a category from another project" do
    patch(
      "#{api_path("/articles/#{@article.id}")}.json",
      :params => {:article => {:category_id => @other_category.id}},
      :headers => auth
    )
    assert_response :not_found
    assert_equal @category.id, @article.reload.category_id
  end

  test "PATCH article ignores project_id and author_id" do
    patch(
      "#{api_path("/articles/#{@article.id}")}.json",
      :params => {:article => {:title => 'Changed', :project_id => @other_project.id, :author_id => User.find(1).id}},
      :headers => auth
    )
    assert_response :no_content
    @article.reload
    assert_equal 'Changed', @article.title
    assert_equal @project.id, @article.project_id
    assert_equal User.find(2).id, @article.author_id
  end

  test "GET article from another project returns not found" do
    get "#{api_path("/articles/#{@other_article.id}")}.json", :headers => auth
    assert_response :not_found
  end

  test "DELETE article from another project returns not found" do
    assert_no_difference 'KbArticle.count' do
      delete "#{api_path("/articles/#{@other_article.id}")}.json", :headers => auth
    end
    assert_response :not_found
  end

  test "PATCH article enforces manage_own_articles" do
    Role.find(2).add_permission!(:manage_own_articles)

    patch(
      "#{api_path("/articles/#{@article.id}")}.json",
      :params => {:article => {:title => 'Not mine'}},
      :headers => credentials('dlopper', 'foo')
    )
    assert_response :forbidden

    own_article = KbArticle.create!(
      :title => 'Own article', :content => 'Own content',
      :category_id => @category.id, :project_id => @project.id,
      :author_id => User.find(3).id
    )
    patch(
      "#{api_path("/articles/#{own_article.id}")}.json",
      :params => {:article => {:title => 'Own updated'}},
      :headers => credentials('dlopper', 'foo')
    )
    assert_response :no_content
    assert_equal 'Own updated', own_article.reload.title
  end

  %w[json xml].each do |format|
    test "GET article comments.#{format}" do
      @article.comments.create!(:author_id => User.find(2).id, :comments => 'First comment')
      get "#{api_path("/articles/#{@article.id}/comments")}.#{format}", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type
      if format == 'json'
        data = response_data
        assert_equal 1, data['comments'].size
        assert_equal 'First comment', data['comments'].first['comments']
      else
        assert_select 'comments comment comments', :text => 'First comment'
      end
    end

    test "POST article comments.#{format}" do
      assert_difference 'Comment.count' do
        post(
          "#{api_path("/articles/#{@article.id}/comments")}.#{format}",
          :params => {:comment => {:comments => 'New comment'}},
          :headers => auth
        )
      end
      assert_response :created
      assert_equal "application/#{format}", response.media_type
      assert_equal 'New comment', @article.comments.order(:id).last.comments
    end

    test "POST article comments.#{format} with a blank comment returns errors" do
      assert_no_difference 'Comment.count' do
        post(
          "#{api_path("/articles/#{@article.id}/comments")}.#{format}",
          :params => {:comment => {:comments => ''}},
          :headers => auth
        )
      end
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
    end

    test "DELETE article comment.#{format}" do
      comment = @article.comments.create!(:author_id => User.find(2).id, :comments => 'To delete')
      assert_difference 'Comment.count', -1 do
        delete "#{api_path("/articles/#{@article.id}/comments/#{comment.id}")}.#{format}", :headers => auth
      end
      assert_response :no_content
    end
  end

  test "POST article comments accepts content key" do
    assert_difference 'Comment.count' do
      post(
        "#{api_path("/articles/#{@article.id}/comments")}.json",
        :params => {:comment => {:content => 'Via content key'}},
        :headers => auth
      )
    end
    assert_response :created
    assert_equal 'Via content key', @article.comments.order(:id).last.comments
  end

  test "POST article comments requires comment permission" do
    assert_no_difference 'Comment.count' do
      post(
        "#{api_path("/articles/#{@article.id}/comments")}.json",
        :params => {:comment => {:comments => 'Denied'}},
        :headers => credentials('dlopper', 'foo')
      )
    end
    assert_response :forbidden
  end

  %w[json xml].each do |format|
    test "POST article rate.#{format}" do
      post(
        "#{api_path("/articles/#{@article.id}/rate")}.#{format}",
        :params => {:rating => 4},
        :headers => auth
      )
      assert_response :no_content
      assert_equal 1, @article.reload.rated_count
      assert_equal 4.0, @article.rating_average.to_f
    end
  end

  test "POST article rate for another project article returns not found" do
    post "#{api_path("/articles/#{@other_article.id}/rate")}.json", :params => {:rating => 4}, :headers => auth
    assert_response :not_found
  end

  %w[json xml].each do |format|
    test "GET article version.#{format}" do
      @article.update!(:content => 'Content 2')
      get "#{api_path("/articles/#{@article.id}/version")}.#{format}?version=1", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type
      if format == 'json'
        data = response_data
        assert_equal @article.id, data['version']['article_id']
        assert_equal 1, data['version']['number']
        assert_equal 'Content 1', data['version']['content']
      else
        assert_select 'version number', :text => '1'
        assert_select 'version content', :text => 'Content 1'
      end
    end

    test "GET article diff.#{format}" do
      @article.update!(:content => 'Content 2')
      get "#{api_path("/articles/#{@article.id}/diff/2")}.#{format}?version_from=1", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type
      if format == 'json'
        data = response_data
        assert_equal 1, data['diff']['from']['number']
        assert_equal 2, data['diff']['to']['number']
        assert data['diff'].key?('html')
      else
        assert_select 'diff from number', :text => '1'
        assert_select 'diff to number', :text => '2'
      end
    end

    test "POST article revert.#{format}" do
      @article.update!(:content => 'Content 2')
      post(
        "#{api_path("/articles/#{@article.id}/revert")}.#{format}",
        :params => {:version => 1},
        :headers => auth
      )
      assert_response :success
      assert_equal "application/#{format}", response.media_type
      assert_equal 'Content 1', @article.reload.content
    end
  end

  test "GET article version requires history permission" do
    get "#{api_path("/articles/#{@article.id}/version")}.json?version=1", :headers => credentials('dlopper', 'foo')
    assert_response :forbidden
  end

  test "GET articles requires authentication" do
    get "#{api_path('/articles')}.json"
    assert_response :unauthorized
  end

  test "GET articles with view_kb_articles permission succeeds" do
    get "#{api_path('/articles')}.json", :headers => credentials('dlopper', 'foo')
    assert_response :success
  end

  test "POST articles without create permission returns forbidden" do
    assert_no_difference 'KbArticle.count' do
      post(
        "#{api_path('/articles')}.json",
        :params => {:article => {:title => 'Denied', :content => 'Body', :category_id => @category.id}},
        :headers => credentials('dlopper', 'foo')
      )
    end
    assert_response :forbidden
  end

  test "GET articles returns forbidden when knowledgebase module is disabled" do
    @project.enabled_module_names = @project.enabled_module_names - ['knowledgebase']
    @project.save!
    get "#{api_path('/articles')}.json", :headers => auth
    assert_response :forbidden
  end
end
