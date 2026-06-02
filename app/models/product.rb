class Product < ApplicationRecord
  STATUSES = %w[draft active archived].freeze
  SEARCH_SIMILARITY_THRESHOLD = 0.15

  before_validation :normalize_currency
  before_validation :set_slug, if: -> { slug.blank? && name.present? }

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true
  validates :sku, uniqueness: true, allow_blank: true
  validates :description, length: { maximum: 2_000 }, allow_blank: true
  validates :price_cents,
    numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :currency, presence: true, length: { is: 3 }
  validates :stock_quantity,
    numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :status, inclusion: { in: STATUSES }

  has_many :wishlist_items, dependent: :delete_all
  has_many :product_taxons, dependent: :delete_all
  has_many :taxons, through: :product_taxons

  scope :active, -> { where(status: "active") }
  scope :for_taxon_slug, ->(taxon_slug) {
    taxon_ids = Taxon.self_and_descendant_ids_for_slug(taxon_slug)

    taxon_ids.any? ? where(id: ProductTaxon.where(taxon_id: taxon_ids).select(:product_id)) : none
  }
  scope :search_by_name, ->(query) {
    term = query.to_s.strip
    next all if term.blank?

    pattern = "%#{sanitize_sql_like(term)}%"
    similarity_order = sanitize_sql_array([
      "similarity(products.name, ?) DESC",
      term
    ])

    where(
      "products.name ILIKE :pattern OR similarity(products.name, :term) > :threshold",
      pattern: pattern,
      term: term,
      threshold: SEARCH_SIMILARITY_THRESHOLD
    ).order(Arel.sql(similarity_order))
  }

  private

  def normalize_currency
    self.currency = currency.to_s.upcase if currency.present?
  end

  def set_slug
    self.slug = name.parameterize
  end
end
