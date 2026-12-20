require File.expand_path('../test_helper', __dir__)

class CategoriesControllerTest < Redmine::ApiTest::Base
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
    @second_category = KbCategory.create!(:title => 'Category 2', :description => 'Description 2', :project_id => @project.id)

    @other_project = Project.find(2)
    @other_project.enabled_module_names = (@other_project.enabled_module_names + ['knowledgebase']).uniq
    @other_project.save!
    @other_category = KbCategory.create!(:title => 'Other category', :project_id => @other_project.id)
  end

  def api_path(path)
    "/projects/#{@project.identifier}/knowledgebase#{path}"
  end

  def auth
    credentials('jsmith')
  end

  %w[json xml].each do |format|
    test "GET categories.#{format} returns categories with metadata" do
      get "#{api_path('/categories')}.#{format}", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type

      if format == 'json'
        data = response_data
        assert_equal 2, data['total_count']
        assert_kind_of Array, data['categories']
        assert_equal 2, data['categories'].size
        assert_equal @category.id, data['categories'].first['id']
        assert_equal @project.id, data['categories'].first['project']['id']
        assert data['categories'].first.key?('lft')
      else
        assert_select 'categories[type=array][total_count="2"]'
        assert_select 'categories category id', :text => @category.id.to_s
      end
    end

    test "GET category.#{format} returns the category" do
      get "#{api_path("/categories/#{@category.id}")}.#{format}", :headers => auth
      assert_response :success
      assert_equal "application/#{format}", response.media_type

      if format == 'json'
        data = response_data
        category = data['category']
        assert_equal @category.id, category['id']
        assert_equal 'Category 1', category['title']
        assert_equal 'Description 1', category['description']
        assert_equal @project.id, category['project']['id']
        assert_equal 0, category['articles_count']
      else
        assert_select 'category > id', :text => @category.id.to_s
        assert_select 'category > title', :text => 'Category 1'
      end
    end

    test "POST categories.#{format} creates a category" do
      assert_difference 'KbCategory.count' do
        post(
          "#{api_path('/categories')}.#{format}",
          :params => {:category => {:title => 'New category', :description => 'New description'}},
          :headers => auth
        )
      end
      assert_response :created
      assert_equal "application/#{format}", response.media_type
      assert response.headers['Location'].present?

      category = KbCategory.order(:id).last
      assert_equal 'New category', category.title
      assert_equal @project.id, category.project_id
    end

    test "POST categories.#{format} with invalid attributes returns errors" do
      assert_no_difference 'KbCategory.count' do
        post(
          "#{api_path('/categories')}.#{format}",
          :params => {:category => {:title => ''}},
          :headers => auth
        )
      end
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
    end

    test "PATCH category.#{format} updates the category" do
      patch(
        "#{api_path("/categories/#{@category.id}")}.#{format}",
        :params => {:category => {:title => 'Updated category', :description => 'Updated description'}},
        :headers => auth
      )
      assert_response :no_content
      @category.reload
      assert_equal 'Updated category', @category.title
      assert_equal 'Updated description', @category.description
    end

    test "PATCH category.#{format} with invalid attributes returns errors" do
      patch(
        "#{api_path("/categories/#{@category.id}")}.#{format}",
        :params => {:category => {:title => ''}},
        :headers => auth
      )
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
      assert_equal 'Category 1', @category.reload.title
    end

    test "DELETE category.#{format} deletes an empty category" do
      assert_difference 'KbCategory.count', -1 do
        delete "#{api_path("/categories/#{@second_category.id}")}.#{format}", :headers => auth
      end
      assert_response :no_content
    end
  end

  test "POST categories accepts parent_id from the category payload" do
    assert_difference 'KbCategory.count' do
      post(
        "#{api_path('/categories')}.json",
        :params => {:category => {:title => 'Child category', :parent_id => @category.id}},
        :headers => auth
      )
    end
    assert_response :created
    child = KbCategory.order(:id).last
    assert_equal @category.id, child.parent_id
  end

  test "POST categories accepts top-level parent_id" do
    assert_difference 'KbCategory.count' do
      post(
        "#{api_path('/categories')}.json",
        :params => {:category => {:title => 'Child category'}, :parent_id => @category.id},
        :headers => auth
      )
    end
    assert_response :created
    child = KbCategory.order(:id).last
    assert_equal @category.id, child.parent_id
  end

  test "POST categories with root_category ignores parent_id" do
    post(
      "#{api_path('/categories')}.json",
      :params => {:category => {:title => 'Root category'}, :parent_id => @category.id, :root_category => 'yes'},
      :headers => auth
    )
    assert_response :created
    assert_nil KbCategory.order(:id).last.parent_id
  end

  test "POST categories rejects a parent from another project" do
    assert_no_difference 'KbCategory.count' do
      post(
        "#{api_path('/categories')}.json",
        :params => {:category => {:title => 'Cross project child'}, :parent_id => @other_category.id},
        :headers => auth
      )
    end
    assert_response :not_found
  end

  test "PATCH category moves the category under a parent" do
    patch(
      "#{api_path("/categories/#{@second_category.id}")}.json",
      :params => {:category => {:parent_id => @category.id}},
      :headers => auth
    )
    assert_response :no_content
    assert_equal @category.id, @second_category.reload.parent_id
  end

  test "PATCH category rejects a parent from another project" do
    patch(
      "#{api_path("/categories/#{@category.id}")}.json",
      :params => {:parent_id => @other_category.id},
      :headers => auth
    )
    assert_response :not_found
    assert_nil @category.reload.parent_id
  end

  test "PATCH category with root_category moves it to root" do
    child = KbCategory.create!(:title => 'Child', :project_id => @project.id)
    child.move_to_child_of(@category)
    patch(
      "#{api_path("/categories/#{child.id}")}.json",
      :params => {:root_category => 'yes'},
      :headers => auth
    )
    assert_response :no_content
    assert_nil child.reload.parent_id
  end

  test "DELETE category with articles returns errors" do
    KbArticle.create!(
      :title => 'Article in category', :content => 'Body',
      :category_id => @category.id, :project_id => @project.id,
      :author_id => User.find(2).id
    )
    %w[json xml].each do |format|
      assert_no_difference 'KbCategory.count' do
        delete "#{api_path("/categories/#{@category.id}")}.#{format}", :headers => auth
      end
      assert_response :unprocessable_content
      assert_equal "application/#{format}", response.media_type
    end
  end

  test "DELETE category with subcategories returns errors" do
    child = KbCategory.create!(:title => 'Child', :project_id => @project.id)
    child.move_to_child_of(@category)
    assert_no_difference 'KbCategory.count' do
      delete "#{api_path("/categories/#{@category.id}")}.json", :headers => auth
    end
    assert_response :unprocessable_content
    assert KbCategory.exists?(@category.id)
  end

  test "GET categories requires authentication" do
    get "#{api_path('/categories')}.json"
    assert_response :unauthorized
  end

  test "GET categories with view_kb_articles permission succeeds" do
    get "#{api_path('/categories')}.json", :headers => credentials('dlopper', 'foo')
    assert_response :success
  end

  test "POST categories requires create_article_categories permission" do
    assert_no_difference 'KbCategory.count' do
      post(
        "#{api_path('/categories')}.json",
        :params => {:category => {:title => 'Denied'}},
        :headers => credentials('dlopper', 'foo')
      )
    end
    assert_response :forbidden
  end

  test "PATCH and DELETE categories require manage_article_categories permission" do
    Role.find(2).add_permission!(:create_article_categories)

    assert_difference 'KbCategory.count' do
      post(
        "#{api_path('/categories')}.json",
        :params => {:category => {:title => 'Created by developer'}},
        :headers => credentials('dlopper', 'foo')
      )
    end
    assert_response :created
    created = KbCategory.order(:id).last

    patch(
      "#{api_path("/categories/#{created.id}")}.json",
      :params => {:category => {:title => 'Denied'}},
      :headers => credentials('dlopper', 'foo')
    )
    assert_response :forbidden

    assert_no_difference 'KbCategory.count' do
      delete "#{api_path("/categories/#{created.id}")}.json", :headers => credentials('dlopper', 'foo')
    end
    assert_response :forbidden
  end
end
