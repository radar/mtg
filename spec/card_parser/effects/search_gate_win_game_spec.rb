# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{3}, {T}, Return ~ to its owner's hand: Search your library for a Gate card, put it onto the battlefield, then shuffle. If you control ten or more Gates with different names, you win the game.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Labyrinth End\nLand\nThis land enters tapped.\n{T}: Add {C}.\n{3}, {T}, Return this land to its owner's hand: Search your library for a Gate card, put it onto the battlefield, then shuffle. If you control ten or more Gates with different names, you win the game.\n"
  end

  GATES = %w[Azorius Boros Dimir Golgari Gruul Izzet Orzhov Rakdos Selesnya].map { "#{_1} Guildgate" }.freeze

  before do
    unless Magic::Cards.const_defined?(:ParsedLabyrinthEnd)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:maze) { ResolvePermanent("Parsed Labyrinth End", owner: p1).tap(&:untap!) }
  let!(:simic) { Card("Simic Guildgate", owner: p1).tap { p1.library.add(_1) } }

  def activate
    p1.add_mana(red: 3)
    p1.activate_ability(ability: maze.activated_abilities.last) { _1.pay_mana(generic: { red: 3 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns itself to hand and puts a Gate onto the battlefield" do
    activate
    expect(game.choices.last.choices).to eq([simic])
    game.resolve_choice!(targets: [simic])

    expect(p1.hand.cards.map(&:name)).to include("Parsed Labyrinth End")
    expect(p1.permanents.map(&:name)).to include("Simic Guildgate")
    expect(p2).not_to be_lost
  end

  it "wins the game with ten Gates with different names" do
    GATES.each { ResolvePermanent(_1, owner: p1) }
    activate
    game.resolve_choice!(targets: [simic])

    expect(p2).to be_lost
    expect(game.winner).to eq(p1)
  end

  it "doesn't win when two of the ten Gates share a name" do
    (GATES.first(8) + [GATES.first]).each { ResolvePermanent(_1, owner: p1) }
    activate
    game.resolve_choice!(targets: [simic])

    expect(p1.permanents.count { _1.type?("Gate") }).to eq(10)
    expect(p2).not_to be_lost
  end
end
