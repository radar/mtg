# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Sacrifice any number of creatures. Search your library and/or graveyard for a creature card with mana value less than or equal to the number of creatures sacrificed this way and put it onto the battlefield. If you search your library this way, shuffle." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Tide {2}{G}
      Enchantment — Saga
      I — Draw a card.
      II — Draw a card.
      III — Draw a card.
      IV — Sacrifice any number of creatures. Search your library and/or graveyard for a creature card with mana value less than or equal to the number of creatures sacrificed this way and put it onto the battlefield. If you search your library this way, shuffle.
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTide)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:giant) { ResolvePermanent("Serra Angel", owner: p1) }
  let(:in_graveyard) { Card("Grizzly Bears", owner: p1) }
  let(:in_library) { Card("Grizzly Bears", owner: p1) }

  def chapter_four
    saga = ResolvePermanent("Parsed Tide", owner: p1)
    Magic::Cards::ParsedTide::Chapter4.new(actor: saga).resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "sacrifices the chosen creatures, then finds a creature card no bigger than that number" do
    p1.graveyard.add(in_graveyard)
    chapter_four
    game.resolve_choice!(sacrifices: [bears, giant])
    game.settle!

    expect(p1.creatures).to be_empty
    expect(game.choices.last.choices.map(&:name)).to contain_exactly("Grizzly Bears", "Grizzly Bears")
  end

  it "puts a creature found in the library onto the battlefield" do
    p1.library.add(in_library)
    chapter_four
    game.resolve_choice!(sacrifices: [bears, giant])
    game.resolve_choice!(target: in_library)
    game.settle!

    expect(p1.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p1.library.cards).not_to include(in_library)
  end

  it "finds only mana value 0 cards when nothing is sacrificed" do
    p1.graveyard.add(in_graveyard)
    chapter_four
    game.skip_choice!

    expect(game.choices.last.choices).to be_empty
  end
end
