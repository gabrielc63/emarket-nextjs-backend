class AddTrigramSearchToProducts < ActiveRecord::Migration[8.0]
  def change
    enable_extension "pg_trgm"

    add_index :products,
      :name,
      using: :gin,
      opclass: :gin_trgm_ops,
      name: "index_products_on_name_trigram"
  end
end
