# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated explore" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  def explored_events = game.current_turn.events.select { _1.is_a?(Magic::Events::PermanentExplored) }
  def plus_ones(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  def put_on_top(*names)
    names.reverse.map { Card(_1, owner: p1) }.each { p1.library.add(_1) }
  end

  describe "When ~ enters, it explores. (Merfolk Branchwalker)" do
    before { load_card("Merfolk Branchwalker {1}{G}\nCreature — Merfolk Scout\nWhen this creature enters, it explores.\n2/1") }

    it "puts a revealed land into the hand" do
      put_on_top("Island")
      walker = ResolvePermanent("Merfolk Branchwalker")
      game.settle!

      expect(p1.hand.cards.map(&:name)).to include("Island")
      expect(walker.power).to eq(2)
      expect(explored_events.map(&:permanent)).to eq([walker])
    end

    it "puts a +1/+1 counter on it for a nonland card, which may go to the graveyard" do
      put_on_top("Wood Elves")
      walker = ResolvePermanent("Merfolk Branchwalker")
      game.settle!

      expect(walker.power).to eq(3)
      game.resolve_choice!
      expect(p1.graveyard.cards.map(&:name)).to eq(["Wood Elves"])
      expect(explored_events.size).to eq(1)
    end
  end

  it "explores twice: When ~ enters, it explores, then it explores again. (Jadelight Ranger)" do
    load_card("Jadelight Ranger {1}{G}{G}\nCreature — Merfolk Scout Ranger\nWhen this creature enters, it explores, then it explores again.\n2/1")
    put_on_top("Wood Elves", "Forest")
    ranger = ResolvePermanent("Jadelight Ranger")
    game.settle!

    expect(ranger.power).to eq(3)
    game.resolve_choice! # Wood Elves into the graveyard, then the second explore reveals Forest
    expect(p1.hand.cards.map(&:name)).to include("Forest")
    expect(ranger.power).to eq(3)
    expect(explored_events.size).to eq(2)
  end

  it "explores X times for the X paid (Jadelight Spelunker)" do
    klass = load_card("Jadelight Spelunker {X}{G}\nCreature — Merfolk Scout\nWhen this creature enters, it explores X times.\n1/1")
    put_on_top("Forest", "Wood Elves")
    card = klass.new(game:, owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 3)
    p1.cast(card:, value_for_x: 2) { |a| a.pay_mana(x: { green: 2 }, green: 1) }
    game.settle!

    spelunker = p1.creatures.by_name("Jadelight Spelunker").first
    expect(p1.hand.cards.map(&:name)).to include("Forest")
    expect(spelunker.power).to eq(2)
    game.skip_choice!
    expect(explored_events.size).to eq(2)
  end

  it "explores when dealing combat damage (Emperor's Vanguard)" do
    load_card("Emperor's Vanguard {3}{G}\nCreature — Human Scout\nWhenever this creature deals combat damage to a player, it explores.\n4/3")
    vanguard = ResolvePermanent("Emperor's Vanguard")
    put_on_top("Forest")
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: vanguard, target: p2)
    current_turn.attackers_declared!
    go_to_combat_damage!
    game.settle!

    expect(p1.hand.cards.map(&:name)).to include("Forest")
    expect(explored_events.map(&:permanent)).to eq([vanguard])
  end

  it "has the target explore: Target creature you control explores." do
    load_card("Test Expedition {G}\nSorcery\nTarget creature you control explores.")
    bears = ResolvePermanent("Grizzly Bears")
    put_on_top("Wood Elves")
    cast_and_resolve(card: Card("Test Expedition", owner: p1), player: p1, targeting: bears)

    expect(bears.power).to eq(3)
    expect(game.choices.first).to be_a(Magic::Choice::Explore)
  end

  it "has the returned creature explore twice (Defossilize)" do
    load_card("Defossilize {4}{B}\nSorcery\nReturn target creature card from your graveyard to the battlefield. That creature explores, then it explores again.")
    bears = Card("Grizzly Bears", owner: p1)
    p1.graveyard.add(bears)
    put_on_top("Forest", "Island")
    cast_and_resolve(card: Card("Defossilize", owner: p1), player: p1, targeting: bears)

    returned = p1.creatures.by_name("Grizzly Bears").first
    expect(returned).not_to be_nil
    expect(p1.hand.cards.map(&:name)).to include("Forest", "Island")
    expect(explored_events.map(&:permanent)).to eq([returned, returned])
  end

  it "has the entering creature explore: Whenever a creature you control enters, it explores. (Path of Discovery)" do
    load_card("Path of Discovery {3}{G}\nEnchantment\nWhenever a creature you control enters, it explores.")
    ResolvePermanent("Path of Discovery")
    put_on_top("Forest")
    bears = ResolvePermanent("Grizzly Bears")
    game.settle!

    expect(p1.hand.cards.map(&:name)).to include("Forest")
    expect(explored_events.map(&:permanent)).to eq([bears])
  end

  it "has each creature of a type explore, one after another" do
    load_card("Test Tide {2}{U}\nEnchantment\nAt the beginning of combat on your turn, each Merfolk creature you control explores.")
    load_card("Test Merfolk {U}\nCreature — Merfolk\n1/1")
    ResolvePermanent("Test Tide")
    first = ResolvePermanent("Test Merfolk")
    second = ResolvePermanent("Test Merfolk")
    bears = ResolvePermanent("Grizzly Bears")
    put_on_top("Wood Elves", "Forest")
    current_turn.beginning_of_combat!
    game.settle!

    expect(game.choices.size).to eq(1)
    game.resolve_choice!
    expect(p1.hand.cards.map(&:name)).to include("Forest")
    expect(explored_events.map(&:permanent)).to eq([first, second])
    expect([plus_ones(first), plus_ones(second), plus_ones(bears)]).to eq([1, 0, 0])
  end

  describe "Whenever a creature you control explores (Wildgrowth Walker)" do
    let!(:walker) do
      load_card("Wildgrowth Walker {1}{G}\nCreature — Elemental\nWhenever a creature you control explores, put a +1/+1 counter on this creature and you gain 3 life.\n1/3")
      ResolvePermanent("Wildgrowth Walker")
    end

    it "grows and gains life after the explore" do
      put_on_top("Forest")
      Magic::Choice::Explore.add(game:, actor: ResolvePermanent("Grizzly Bears"))
      game.settle!

      expect(plus_ones(walker)).to eq(1)
      expect(p1.life).to eq(23)
    end

    it "ignores an opponent's creature exploring" do
      p2.library.add(Card("Forest", owner: p2))
      Magic::Choice::Explore.add(game:, actor: ResolvePermanent("Grizzly Bears", owner: p2))
      game.settle!

      expect(plus_ones(walker)).to eq(0)
    end
  end

  describe "Whenever a creature you control explores a nonland card" do
    let!(:watcher) do
      load_card("Test Watcher {1}{G}\nCreature — Elf\nWhenever a creature you control explores a nonland card, put a +1/+1 counter on this creature.\n1/1")
      ResolvePermanent("Test Watcher")
    end
    let(:bears) { ResolvePermanent("Grizzly Bears") }

    it "triggers for a nonland card" do
      put_on_top("Wood Elves")
      Magic::Choice::Explore.add(game:, actor: bears)
      game.skip_choice!
      game.settle!

      expect(plus_ones(watcher)).to eq(1)
    end

    it "does not trigger for a land, or for an empty library" do
      put_on_top("Forest")
      Magic::Choice::Explore.add(game:, actor: bears)
      game.settle!
      [*p1.library.cards].each { p1.library.remove(_1) }
      Magic::Choice::Explore.add(game:, actor: bears)
      game.settle!

      expect(explored_events.size).to eq(2)
      expect(plus_ones(watcher)).to eq(0)
    end
  end

  it "refuses effects after an explore, which would run before its choice resolved" do
    expect { generate("Test Probe {1}{G}\nCreature — Elf\nWhen this creature enters, it explores. You gain 2 life.\n1/1") }
      .to raise_error(Magic::CardParser::UnsupportedCard)
  end
end
