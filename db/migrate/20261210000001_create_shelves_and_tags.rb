class CreateShelvesAndTags < ActiveRecord::Migration[8.1]
  def change
    create_table :shelves do |t|
      t.string :name, null: false, index: { unique: true }
      t.text :description
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    create_table :shelvings do |t|
      t.references :shelf, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.integer :position, null: false, default: 0
      t.index [ :shelf_id, :book_id ], unique: true
    end

    create_table :tags do |t|
      t.string :name, null: false, index: { unique: true }
      t.timestamps
    end

    create_table :taggings do |t|
      t.references :tag, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.index [ :tag_id, :book_id ], unique: true
    end
  end
end
