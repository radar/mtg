# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, mill four cards, then you may put a creature or land card from among the milled cards on top of your library." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Library Sculptor {1}{G}
      Creature — Elf Druid
      When ~ enters, mill four cards, then you may put a creature or land card from among the milled cards on top of your library.
      1/1
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    p1.library.add(Card("Forest", owner: p1))
    p1.library.add(Card("Lightning Bolt", owner: p1))
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.library.add(Card("Island", owner: p1))
    ResolvePermanent("Parsed Library Sculptor", owner: p1)
  end

  it "mills four cards and puts the chosen creature or land card on top of the library" do
    choice = game.choices.first
    expect(choice.choices.map(&:name)).to contain_exactly("Island", "Grizzly Bears", "Forest")
    bears = choice.choices.find { _1.name == "Grizzly Bears" }

    game.resolve_choice!(target: bears)

    expect(p1.library.first.name).to eq("Grizzly Bears")
    expect(p1.graveyard.cards.map(&:name)).to include("Lightning Bolt")
    expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
  end

  it "leaves everything in the graveyard when declined" do
    game.skip_choice!

    expect(p1.graveyard.cards.map(&:name)).to include("Island", "Grizzly Bears", "Lightning Bolt", "Forest")
  end

  it "cannot put a noncreature, nonland card on top" do
    bolt = game.choices.first.cards.find { _1.name == "Lightning Bolt" }

    expect { game.resolve_choice!(target: bolt) }.to raise_error(ArgumentError, /not a valid choice/)
  end
end
