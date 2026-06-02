require "rails_helper"

RSpec.describe "V1::Products", type: :request do
  describe "GET /v1/products" do
    it "returns active products only" do
      active_product = create(
        :product,
        name: "Wireless Headphones",
        slug: "wireless-headphones"
      )

      draft_product = create(
        :product,
        :draft,
        name: "Draft Laptop",
        slug: "draft-laptop"
      )

      get v1_products_path(format: :json)

      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      names = body.map { |product| product.fetch("name") }

      expect(names).to include(active_product.name)
      expect(names).not_to include(draft_product.name)
    end

    it "filters products by taxon slug" do
      taxonomy = create(:taxonomy)
      audio = create(:taxon, taxonomy: taxonomy, name: "Audio", slug: "electronics-audio")
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")
      other_product = create(:product, name: "Running Shoes", slug: "running-shoes")

      create(:product_taxon, product: matching_product, taxon: audio)

      get v1_products_path(format: :json), params: { taxon: "electronics-audio" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to contain_exactly(matching_product.name)
      expect(names).not_to include(other_product.name)
    end

    it "filters products by parent taxon slug and includes descendants" do
      taxonomy = create(:taxonomy)
      electronics = create(:taxon, taxonomy: taxonomy, name: "Electronics", slug: "electronics")
      audio = create(:taxon, taxonomy: taxonomy, parent: electronics, name: "Audio", slug: "electronics-audio")
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")
      other_product = create(:product, name: "Running Shoes", slug: "running-shoes")

      create(:product_taxon, product: matching_product, taxon: audio)

      get v1_products_path(format: :json), params: { taxon: "electronics" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to contain_exactly(matching_product.name)
      expect(names).not_to include(other_product.name)
    end

    it "does not return draft products when filtering by taxon" do
      taxonomy = create(:taxonomy)
      audio = create(:taxon, taxonomy: taxonomy, name: "Audio", slug: "electronics-audio")
      draft_product = create(:product, :draft, name: "Draft Headphones", slug: "draft-headphones")

      create(:product_taxon, product: draft_product, taxon: audio)

      get v1_products_path(format: :json), params: { taxon: "electronics-audio" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to be_empty
    end

    it "returns an empty list for an unknown taxon slug" do
      create(:product, name: "Wireless Headphones", slug: "wireless-headphones")

      get v1_products_path(format: :json), params: { taxon: "unknown-category" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to be_empty
    end

    it "searches products by partial name" do
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")
      other_product = create(:product, name: "Running Shoes", slug: "running-shoes")

      get v1_products_path(format: :json), params: { q: "head" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to include(matching_product.name)
      expect(names).not_to include(other_product.name)
    end

    it "searches products by name case-insensitively" do
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")

      get v1_products_path(format: :json), params: { q: "HEADPHONES" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to contain_exactly(matching_product.name)
    end

    it "searches products by similar name" do
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")
      other_product = create(:product, name: "Running Shoes", slug: "running-shoes")

      get v1_products_path(format: :json), params: { q: "hedphones" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to include(matching_product.name)
      expect(names).not_to include(other_product.name)
    end

    it "does not return draft products when searching by name" do
      create(:product, :draft, name: "Draft Headphones", slug: "draft-headphones")

      get v1_products_path(format: :json), params: { q: "headphones" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to be_empty
    end

    it "combines product name search with taxon filtering" do
      taxonomy = create(:taxonomy)
      audio = create(:taxon, taxonomy: taxonomy, name: "Audio", slug: "electronics-audio")
      footwear = create(:taxon, taxonomy: taxonomy, name: "Footwear", slug: "fashion-footwear")
      matching_product = create(:product, name: "Wireless Headphones", slug: "wireless-headphones")
      wrong_taxon_product = create(:product, name: "Studio Headphones", slug: "studio-headphones")

      create(:product_taxon, product: matching_product, taxon: audio)
      create(:product_taxon, product: wrong_taxon_product, taxon: footwear)

      get v1_products_path(format: :json), params: { q: "headphones", taxon: "electronics-audio" }

      expect(response).to have_http_status(:ok)

      names = JSON.parse(response.body).map { |product| product.fetch("name") }
      expect(names).to contain_exactly(matching_product.name)
    end

    it "returns an empty list for an unknown product name search" do
      create(:product, name: "Wireless Headphones", slug: "wireless-headphones")

      get v1_products_path(format: :json), params: { q: "nonexistent" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to be_empty
    end
  end

  describe "GET /v1/products/:id" do
    it "returns an active product" do
      product = create(
        :product,
        name: "Wireless Headphones",
        slug: "wireless-headphones",
        price_cents: 12999
      )

      get v1_product_path(product, format: :json)

      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body.fetch("id")).to eq(product.id)
      expect(body.fetch("name")).to eq(product.name)
      expect(body.fetch("price_cents")).to eq(product.price_cents)
    end

    it "does not return draft products" do
      product = create(
        :product,
        :draft,
        name: "Draft Laptop",
        slug: "draft-laptop"
      )

      get v1_product_path(product, format: :json)

      expect(response).to have_http_status(:not_found)
    end
  end
end
