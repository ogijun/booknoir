class CreateCatalog < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :isbn13, null: false, index: { unique: true }
      t.string :isbn10
      t.string :title, null: false
      t.string :subtitle
      t.string :volume
      t.string :publisher
      t.date :published_on
      t.string :published_text
      t.integer :pages
      t.string :language
      t.text :description
      t.string :binding
      t.date :acquired_on
      t.string :location
      t.string :status, null: false, default: "owned"
      t.text :memo
      t.string :cover_status, null: false, default: "none"
      t.datetime :looked_up_at
      t.timestamps
    end

    create_table :authors do |t|
      t.string :name, null: false, index: { unique: true }
      t.string :name_kana
      t.timestamps
    end

    create_table :authorships do |t|
      t.references :book, null: false, foreign_key: true
      t.references :author, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :role
      t.timestamps
      t.index [ :book_id, :position ], unique: true
    end

    create_table :source_records do |t|
      t.references :book, null: false, foreign_key: true
      t.string :source, null: false
      t.string :url
      t.string :attribution, null: false
      t.json :payload
      t.datetime :fetched_at
      t.timestamps
    end
  end
end
