class CreatePublications < ActiveRecord::Migration[8.1]
  def change
    create_table :publications do |t|
      t.string :title, null: false
      t.string :slug, null: false, index: { unique: true }
      t.text :description
      t.datetime :published_at
      t.timestamps
    end

    create_table :publication_items do |t|
      t.references :publication, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.integer :position, null: false, default: 0
      t.text :note
      t.index [ :publication_id, :book_id ], unique: true
      t.timestamps
    end
  end
end
